#!/usr/bin/env python3
"""Writes the blank Word, Excel and PowerPoint documents into Resources/Templates.

Usage: scripts/make-office-templates.py <output-dir>
Each file is a minimal but complete OOXML package, so Office, WPS and iWork all open it.
"""
import sys
import zipfile
from pathlib import Path

XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
PKG = "http://schemas.openxmlformats.org/package/2006"
DOC = "http://schemas.openxmlformats.org/officeDocument/2006"
CT = "application/vnd.openxmlformats-officedocument"
A = "http://schemas.openxmlformats.org/drawingml/2006/main"
P = "http://schemas.openxmlformats.org/presentationml/2006/main"


def content_types(overrides):
    items = "".join(f'<Override PartName="{part}" ContentType="{ctype}"/>' for part, ctype in overrides)
    return (XML + f'<Types xmlns="{PKG}/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>' + items + "</Types>")


def rels(items):
    body = "".join(f'<Relationship Id="rId{i}" Type="{DOC}/relationships/{kind}" Target="{target}"/>'
                   for i, (kind, target) in enumerate(items, 1))
    return XML + f'<Relationships xmlns="{PKG}/relationships">{body}</Relationships>'


def write(path, parts):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as package:
        for name, data in parts:
            # A fixed date keeps the output identical from run to run.
            info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            package.writestr(info, data)


def docx(path):
    w = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
    write(path, [
        ("[Content_Types].xml", content_types([
            ("/word/document.xml", f"{CT}.wordprocessingml.document.main+xml"),
            ("/word/styles.xml", f"{CT}.wordprocessingml.styles+xml")])),
        ("_rels/.rels", rels([("officeDocument", "word/document.xml")])),
        ("word/_rels/document.xml.rels", rels([("styles", "styles.xml")])),
        ("word/document.xml", XML + f'<w:document xmlns:w="{w}"><w:body><w:p/>'
         '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
         '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="708" w:footer="708" w:gutter="0"/>'
         '</w:sectPr></w:body></w:document>'),
        ("word/styles.xml", XML + f'<w:styles xmlns:w="{w}"><w:docDefaults><w:rPrDefault><w:rPr>'
         '<w:sz w:val="24"/><w:szCs w:val="24"/></w:rPr></w:rPrDefault><w:pPrDefault/></w:docDefaults>'
         '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
         '</w:styles>'),
    ])


def xlsx(path):
    s = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    write(path, [
        ("[Content_Types].xml", content_types([
            ("/xl/workbook.xml", f"{CT}.spreadsheetml.sheet.main+xml"),
            ("/xl/worksheets/sheet1.xml", f"{CT}.spreadsheetml.worksheet+xml"),
            ("/xl/styles.xml", f"{CT}.spreadsheetml.styles+xml")])),
        ("_rels/.rels", rels([("officeDocument", "xl/workbook.xml")])),
        ("xl/_rels/workbook.xml.rels", rels([("worksheet", "worksheets/sheet1.xml"), ("styles", "styles.xml")])),
        ("xl/workbook.xml", XML + f'<workbook xmlns="{s}" xmlns:r="{DOC}/relationships">'
         '<sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets></workbook>'),
        ("xl/worksheets/sheet1.xml", XML + f'<worksheet xmlns="{s}"><sheetData/></worksheet>'),
        ("xl/styles.xml", XML + f'<styleSheet xmlns="{s}">'
         '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
         '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
         '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
         '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
         '<cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>'
         '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
         '</styleSheet>'),
    ])


def pptx(path):
    ns = f'xmlns:a="{A}" xmlns:r="{DOC}/relationships" xmlns:p="{P}"'
    group = ('<p:nvGrpSpPr><p:cNvPr id="1" name=""/><p:cNvGrpSpPr/><p:nvPr/></p:nvGrpSpPr>'
             '<p:grpSpPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="0" cy="0"/>'
             '<a:chOff x="0" y="0"/><a:chExt cx="0" cy="0"/></a:xfrm></p:grpSpPr>')

    def shape(sid, name, kind, idx="", frame=None):
        xfrm = ""
        if frame:
            x, y, cx, cy = frame
            xfrm = f'<a:xfrm><a:off x="{x}" y="{y}"/><a:ext cx="{cx}" cy="{cy}"/></a:xfrm>'
        index = f' idx="{idx}"' if idx else ""
        return (f'<p:sp><p:nvSpPr><p:cNvPr id="{sid}" name="{name}"/><p:cNvSpPr><a:spLocks noGrp="1"/></p:cNvSpPr>'
                f'<p:nvPr><p:ph type="{kind}"{index}/></p:nvPr></p:nvSpPr><p:spPr>{xfrm}</p:spPr>'
                '<p:txBody><a:bodyPr/><a:lstStyle/><a:p><a:endParaRPr lang="en-US"/></a:p></p:txBody></p:sp>')

    title_frame = (1524000, 1122363, 9144000, 2387600)
    subtitle_frame = (1524000, 3602038, 9144000, 1655762)
    color_map = ('bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" '
                 'accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"')
    colors = [("dk1", "000000"), ("lt1", "FFFFFF"), ("dk2", "44546A"), ("lt2", "E7E6E6"),
              ("accent1", "4472C4"), ("accent2", "ED7D31"), ("accent3", "A5A5A5"), ("accent4", "FFC000"),
              ("accent5", "5B9BD5"), ("accent6", "70AD47"), ("hlink", "0563C1"), ("folHlink", "954F72")]
    scheme = "".join(f'<a:{name}><a:srgbClr val="{value}"/></a:{name}>' for name, value in colors)
    font = '<a:latin typeface="Calibri"/><a:ea typeface=""/><a:cs typeface=""/>'
    fill = '<a:solidFill><a:schemeClr val="phClr"/></a:solidFill>'
    line = f'<a:ln w="9525">{fill}</a:ln>'
    effect = "<a:effectStyle><a:effectLst/></a:effectStyle>"
    theme = (XML + f'<a:theme xmlns:a="{A}" name="Office Theme"><a:themeElements>'
             f'<a:clrScheme name="Office">{scheme}</a:clrScheme>'
             f'<a:fontScheme name="Office"><a:majorFont>{font}</a:majorFont><a:minorFont>{font}</a:minorFont></a:fontScheme>'
             f'<a:fmtScheme name="Office"><a:fillStyleLst>{fill * 3}</a:fillStyleLst><a:lnStyleLst>{line * 3}</a:lnStyleLst>'
             f'<a:effectStyleLst>{effect * 3}</a:effectStyleLst><a:bgFillStyleLst>{fill * 3}</a:bgFillStyleLst></a:fmtScheme>'
             '</a:themeElements></a:theme>')

    def level(size):
        return (f'<a:lvl1pPr algn="ctr"><a:defRPr sz="{size}"><a:solidFill><a:schemeClr val="tx1"/></a:solidFill>'
                '<a:latin typeface="+mn-lt"/></a:defRPr></a:lvl1pPr>')

    master = (XML + f'<p:sldMaster {ns}><p:cSld><p:bg><p:bgRef idx="1001"><a:schemeClr val="bg1"/></p:bgRef></p:bg>'
              f'<p:spTree>{group}{shape(2, "Title Placeholder 1", "title", frame=title_frame)}'
              f'{shape(3, "Text Placeholder 2", "body", "1", subtitle_frame)}</p:spTree></p:cSld>'
              f'<p:clrMap {color_map}/><p:sldLayoutIdLst><p:sldLayoutId id="2147483649" r:id="rId1"/></p:sldLayoutIdLst>'
              f'<p:txStyles><p:titleStyle>{level(4400)}</p:titleStyle><p:bodyStyle>{level(2400)}</p:bodyStyle>'
              '<p:otherStyle/></p:txStyles></p:sldMaster>')
    layout = (XML + f'<p:sldLayout {ns} type="title" preserve="1"><p:cSld name="Title Slide"><p:spTree>{group}'
              f'{shape(2, "Title 1", "ctrTitle", frame=title_frame)}{shape(3, "Subtitle 2", "subTitle", "1", subtitle_frame)}'
              '</p:spTree></p:cSld><p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sldLayout>')
    slide = (XML + f'<p:sld {ns}><p:cSld><p:spTree>{group}{shape(2, "Title 1", "ctrTitle")}'
             f'{shape(3, "Subtitle 2", "subTitle", "1")}</p:spTree></p:cSld>'
             '<p:clrMapOvr><a:masterClrMapping/></p:clrMapOvr></p:sld>')
    presentation = (XML + f'<p:presentation {ns}><p:sldMasterIdLst><p:sldMasterId id="2147483648" r:id="rId1"/>'
                    '</p:sldMasterIdLst><p:sldIdLst><p:sldId id="256" r:id="rId2"/></p:sldIdLst>'
                    '<p:sldSz cx="12192000" cy="6858000"/><p:notesSz cx="6858000" cy="9144000"/></p:presentation>')
    write(path, [
        ("[Content_Types].xml", content_types([
            ("/ppt/presentation.xml", f"{CT}.presentationml.presentation.main+xml"),
            ("/ppt/slideMasters/slideMaster1.xml", f"{CT}.presentationml.slideMaster+xml"),
            ("/ppt/slideLayouts/slideLayout1.xml", f"{CT}.presentationml.slideLayout+xml"),
            ("/ppt/slides/slide1.xml", f"{CT}.presentationml.slide+xml"),
            ("/ppt/theme/theme1.xml", f"{CT}.theme+xml")])),
        ("_rels/.rels", rels([("officeDocument", "ppt/presentation.xml")])),
        ("ppt/presentation.xml", presentation),
        ("ppt/_rels/presentation.xml.rels", rels([("slideMaster", "slideMasters/slideMaster1.xml"),
                                                  ("slide", "slides/slide1.xml"), ("theme", "theme/theme1.xml")])),
        ("ppt/slideMasters/slideMaster1.xml", master),
        ("ppt/slideMasters/_rels/slideMaster1.xml.rels", rels([("slideLayout", "../slideLayouts/slideLayout1.xml"),
                                                               ("theme", "../theme/theme1.xml")])),
        ("ppt/slideLayouts/slideLayout1.xml", layout),
        ("ppt/slideLayouts/_rels/slideLayout1.xml.rels", rels([("slideMaster", "../slideMasters/slideMaster1.xml")])),
        ("ppt/slides/slide1.xml", slide),
        ("ppt/slides/_rels/slide1.xml.rels", rels([("slideLayout", "../slideLayouts/slideLayout1.xml")])),
        ("ppt/theme/theme1.xml", theme),
    ])


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    docx(out / "blank.docx")
    xlsx(out / "blank.xlsx")
    pptx(out / "blank.pptx")
