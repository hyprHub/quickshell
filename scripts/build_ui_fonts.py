#!/usr/bin/env python3
"""Build the bundled, renamed OFL UI fonts with Lucide compatibility glyphs.
Build-time dependency: fontTools. The installer never builds or downloads fonts.
"""
import argparse
from copy import deepcopy
from pathlib import Path
import json
from fontTools.ttLib import TTFont
from fontTools.fontBuilder import FontBuilder
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen


def normalized_glyph(glyph_set, name, units):
    bounds=BoundsPen(glyph_set);glyph_set[name].draw(bounds)
    if not bounds.bounds:raise ValueError('Empty icon outline: '+name)
    x0,y0,x1,y1=bounds.bounds
    scale=.80*units/max(x1-x0,y1-y0)
    dx=.475*units-(x0+x1)*scale/2
    dy=.35*units-(y0+y1)*scale/2
    recording=DecomposingRecordingPen(glyph_set);glyph_set[name].draw(recording)
    pen=TTGlyphPen(None);recording.replay(TransformPen(pen,(scale,0,0,scale,dx,dy)))
    return pen.glyph()


def add_icons(font, icon_font, glyphs, info):
    units=font['head'].unitsPerEm
    source=icon_font.getGlyphSet();source_map=icon_font.getBestCmap();order=font.getGlyphOrder()
    mapping={}
    for code,name in glyphs.items():
        unicode_value=int(info[name]['unicode'][2:-1])
        source_name=source_map[unicode_value]
        glyph_name='hh'+code.upper()
        font['glyf'][glyph_name]=normalized_glyph(source,source_name,units)
        font['glyf'][glyph_name].recalcBounds(font['glyf'])
        font['hmtx'][glyph_name]=(round(.95*units),font['glyf'][glyph_name].xMin)
        if glyph_name not in order:order.append(glyph_name)
        mapping[int(code,16)]=glyph_name
    font.setGlyphOrder(order)
    # Non-BMP legacy status codes require a format-12 cmap.
    from fontTools.ttLib.tables._c_m_a_p import CmapSubtable
    for platform,encoding in [(0,4),(3,10)]:
        table=next((t for t in font['cmap'].tables if t.format==12 and t.platformID==platform and t.platEncID==encoding),None)
        if table is None:
            table=CmapSubtable.newSubtable(12);table.platformID=platform;table.platEncID=encoding;table.language=0
            table.cmap=dict(font.getBestCmap());font['cmap'].tables.append(table)
        table.cmap.update(mapping)
    font['maxp'].numGlyphs=len(order)


def rename(font,family,style,weight):
    names={1:family,2:style,3:family+' '+style+' 3.0',4:family+' '+style,6:family.replace(' ','')+'-'+style.replace(' ',''),16:family,17:style}
    for name_id,value in names.items():
        font['name'].removeNames(nameID=name_id)
        for platform,encoding,language in [(3,1,0x409),(1,0,0)]:font['name'].setName(value,name_id,platform,encoding,language)
    font['OS/2'].usWeightClass=weight
    font['OS/2'].fsSelection=(font['OS/2'].fsSelection&~(1|32|64)) | (32 if weight>=700 else 64 if weight==400 else 0)
    font['head'].macStyle=1 if weight>=700 else 0


def build(base):
    target=base/'assets/fonts';vendor=target/'vendor'
    registry=json.loads((vendor/'visual-map.json').read_text());info=json.loads((vendor/'lucide-info.json').read_text())
    icon_font=TTFont(vendor/'Lucide.ttf')
    for source,family,slug in [('Inter-Variable.ttf','HyprHub Sans','HyprHubSans'),('JetBrainsMono-Variable.ttf','HyprHub Mono','HyprHubMono')]:
        for weight,style in [(400,'Regular'),(500,'Medium'),(600,'SemiBold'),(700,'Bold')]:
            original=TTFont(vendor/source)
            axes={axis.axisTag:(weight if axis.axisTag=='wght' else 14 if axis.axisTag=='opsz' else axis.defaultValue) for axis in original['fvar'].axes}
            font=instantiateVariableFont(original,axes,inplace=False)
            add_icons(font,icon_font,registry['glyphs'],info);rename(font,family,style,weight)
            font.save(target/(slug+'-'+style+'.ttf'))
    fb=FontBuilder(1000,isTTF=True)
    glyph_names=['.notdef','space']+['hh'+code for code in registry['glyphs']]
    fb.setupGlyphOrder(glyph_names)
    blank=TTGlyphPen(None).glyph();outlines={'.notdef':blank,'space':deepcopy(blank)}
    source=icon_font.getGlyphSet();source_map=icon_font.getBestCmap()
    for code,name in registry['glyphs'].items():
        outlines['hh'+code]=normalized_glyph(source,source_map[int(info[name]['unicode'][2:-1])],1000)
    fb.setupGlyf(outlines)
    fb.setupHorizontalMetrics({name:(950,getattr(fb.font['glyf'][name],'xMin',0)) for name in glyph_names})
    fb.setupHorizontalHeader(ascent=800,descent=-200)
    fb.setupCharacterMap({32:'space',**{int(code,16):'hh'+code for code in registry['glyphs']}})
    fb.setupNameTable({'familyName':'HyprHub Symbols','styleName':'Regular','uniqueFontIdentifier':'HyprHubSymbols-Regular-3.0','fullName':'HyprHub Symbols Regular','psName':'HyprHubSymbols-Regular','version':'Version 3.0','copyright':'Lucide Icons and Contributors; see Lucide-LICENSE.txt','licenseDescription':'ISC License; see Lucide-LICENSE.txt'})
    fb.setupOS2(sTypoAscender=800,sTypoDescender=-200,usWinAscent=850,usWinDescent=200)
    fb.setupPost();fb.save(target/'HyprHubSymbols-Regular.ttf')
    print('Built 8 UI/mono weights and Symbols; mapped',len(registry['glyphs']),'legacy codepoints')

if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('--root',type=Path,default=Path(__file__).resolve().parent.parent)
    build(parser.parse_args().root)
