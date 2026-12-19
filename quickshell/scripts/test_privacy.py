#!/usr/bin/env python3
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import privacy_probe as probe


def node(id, media, state='running', **props):
    return {'id': id, 'type': 'PipeWire:Interface:Node', 'info': {'state': state, 'props': dict({'media.class': media}, **props)}}


def link(source, target, state='active'):
    return {'type': 'PipeWire:Interface:Link', 'info': {'output-node-id': source, 'input-node-id': target, 'state': state}}


class PrivacyTests(unittest.TestCase):
    def test_running_mic_attribution_and_idle_exclusion(self):
        source = node(1, 'Audio/Source')
        stream = node(2, 'Stream/Input/Audio', **{'client.id': 7, 'application.process.id': 123})
        client = {'id': 7, 'type': 'PipeWire:Interface:Client', 'info': {'props': {'application.name': 'Firefox'}}}
        data = [source, stream, client, link(1, 2)]
        rows = probe.pipewire(data)
        self.assertEqual(rows[0]['app'], 'Firefox')
        self.assertEqual(rows[0]['pid'], '123')
        self.assertEqual(rows[0]['kind'], 'mic')
        stream['info']['state'] = 'idle'
        self.assertEqual(probe.pipewire(data), [])

    def test_pipewire_malformed_and_none_fields(self):
        self.assertEqual(probe.pipewire({'not': 'a-list'}), [])
        self.assertEqual(probe.pipewire([None, 'bad', {'id': 1, 'type': None, 'info': None}]), [])
        source = {'id': 1, 'type': 'PipeWire:Interface:Node', 'info': {'state': 'running', 'props': {'media.class': 'Audio/Source', 'node.name': None}}}
        stream = {'id': '2', 'type': 'PipeWire:Interface:Node', 'info': {'state': 'running', 'props': {'media.class': 'Stream/Input/Audio', 'application.name': 'Zoom'}}}
        rows = probe.pipewire([source, stream, link(1, 2)])
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]['app'], 'Zoom')

    def test_playback_and_output_monitor_are_not_microphone(self):
        self.assertEqual(probe.pipewire([node(1, 'Audio/Sink'), node(2, 'Stream/Input/Audio'), link(1, 2)]), [])
        self.assertEqual(probe.pipewire([node(1, 'Audio/Source', **{'node.name': 'sink.monitor'}), node(2, 'Stream/Input/Audio'), link(1, 2)]), [])
        self.assertEqual(probe.pipewire([node(1, 'Audio/Source'), node(2, 'Stream/Output/Audio'), link(1, 2)]), [])

    def test_no_link_or_inactive_link_not_counted(self):
        self.assertEqual(probe.pipewire([node(1, 'Audio/Source'), node(2, 'Stream/Input/Audio'), link(1, 2, 'paused')]), [])

    def test_camera_and_screen_share_are_distinct(self):
        stream = node(2, 'Stream/Input/Video', **{'application.name': 'OBS'})
        camera = node(1, 'Video/Source', **{'api.v4l2.path': '/dev/video0'})
        self.assertEqual(probe.pipewire([camera, stream, link(1, 2)])[0]['kind'], 'camera')
        camera['info']['props'] = {'media.class': 'Video/Source', 'node.name': 'screen-cast'}
        self.assertEqual(probe.pipewire([camera, stream, link(1, 2)]), [])

    def test_camera_fd_same_user_and_no_false_devices(self):
        with tempfile.TemporaryDirectory() as tmp:
            proc = Path(tmp)
            p = proc / '321'
            (p / 'fd').mkdir(parents=True)
            (p / 'comm').write_text('camera-app\n')
            (p / 'fd/4').symlink_to('/dev/video0')
            (p / 'fd/5').symlink_to('/tmp/video0')
            rows, state = probe.camera_fds(proc)
            self.assertEqual(state, 'ok')
            self.assertEqual(rows[0]['app'], 'camera-app')
            self.assertEqual(rows[0]['pid'], '321')
            rows, state = probe.camera_fds(proc, uid=os.getuid() + 1)
            self.assertEqual(rows, [])

    def test_camera_fd_permission_error_and_invalid_utf8_comm(self):
        with tempfile.TemporaryDirectory() as tmp:
            proc = Path(tmp)
            p = proc / '654'
            (p / 'fd').mkdir(parents=True)
            (p / 'comm').write_bytes(b'\xff\xfe')
            (p / 'fd/1').symlink_to('/tmp/blocked')
            (p / 'fd/2').symlink_to('/dev/video0')
            real_readlink = os.readlink

            def fake_readlink(path):
                if str(path).endswith('/1'):
                    raise PermissionError('Denied')
                return real_readlink(path)

            with patch.object(probe.os, 'readlink', side_effect=fake_readlink):
                rows, state = probe.camera_fds(proc)
            self.assertEqual(state, 'partial')
            self.assertEqual(len(rows), 1)
            self.assertEqual(rows[0]['pid'], '654')

    def test_camera_scan_budget_is_explicit(self):
        with tempfile.TemporaryDirectory() as tmp:
            (Path(tmp) / '123').mkdir()
            rows, state = probe.camera_fds(Path(tmp), budget=-1)
            self.assertEqual(state, 'partial')

    def test_camera_duplicate_prefers_pipewire(self):
        a = probe.entry('camera', 'Browser', '123', 'pipewire')
        b = probe.entry('camera', 'Web Process', '123', 'v4l2-open')
        self.assertEqual(probe.deduplicate([a, b, a]), [a])

    def geo(self, active=True, client=True):
        calls = []

        def run(args, timeout=.6):
            calls.append(args)
            if 'ListNames' in args:
                return json.dumps({'data': [['org.freedesktop.GeoClue2']]})
            if 'tree' in args:
                return '/org/freedesktop/GeoClue2/Client/1\n'
            key = args[-1]
            if key == 'InUse':
                return json.dumps({'data': [active]})
            if not client:
                raise RuntimeError('Access denied')
            return json.dumps({'data': [True if key == 'Active' else 'org.gnome.Maps']})

        return run, calls

    def test_geoclue_active_app_and_no_coordinate_queries(self):
        run, calls = self.geo()
        rows, state = probe.location(run, lambda x: True)
        self.assertEqual(state, 'ok')
        self.assertEqual(rows[0]['app'], 'org.gnome.Maps')
        self.assertTrue(all('--auto-start=no' in x for x in calls))
        self.assertFalse(any(any(word in x for word in ('GetClient', 'CreateClient', 'Start', 'Latitude', 'Longitude', 'Location')) for x in calls))

    def test_geoclue_no_client_permissions_preserves_active(self):
        run, _ = self.geo(client=False)
        rows, state = probe.location(run, lambda x: True)
        self.assertEqual(state, 'partial')
        self.assertEqual(rows[0]['kind'], 'location')

    def test_geoclue_inactive_missing_and_stopped(self):
        run, _ = self.geo(active=False)
        self.assertEqual(probe.location(run, lambda x: True), ([], 'ok'))
        self.assertEqual(probe.location(run, lambda x: False), ([], 'unavailable'))
        self.assertEqual(probe.location(lambda args: json.dumps({'data': [[]]}), lambda x: True), ([], 'not-running'))
        self.assertEqual(probe.location(lambda args: json.dumps({'data': []}), lambda x: True), ([], 'unavailable'))

    def test_failed_probes_do_not_claim_no_usage(self):
        with patch.object(probe.shutil, 'which', return_value=None), patch.object(probe, 'camera_fds', return_value=([], 'partial')):
            result = probe.collect()
            self.assertEqual(result['status']['mic'], 'unavailable')
            self.assertEqual(result['status']['camera'], 'partial')

    def test_idle_pipewire_broker_fd_is_not_camera_usage(self):
        broker = probe.entry('camera', 'pipewire', '444', 'v4l2-open')
        direct = probe.entry('camera', 'camera-app', '555', 'v4l2-open')
        with patch.object(probe.shutil, 'which', return_value='/usr/bin/pw-dump'), patch.object(probe, 'command', return_value='[]'), patch.object(probe, 'camera_fds', return_value=([broker, direct], 'ok')), patch.object(probe, 'location', return_value=([], 'not-running')):
            result = probe.collect()
            self.assertEqual(result['entries'], [direct])

    def test_plain_text_labels_and_non_numeric_pid(self):
        row = probe.entry('mic', 'Browser\n\x00', '1;kill', 'pipewire')
        self.assertEqual(row['app'], 'Browser')
        self.assertEqual(row['pid'], '')


if __name__ == '__main__':
    unittest.main()
