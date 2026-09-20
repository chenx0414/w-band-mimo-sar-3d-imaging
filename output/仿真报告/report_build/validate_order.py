# -*- coding: utf-8 -*-
"""检查 docx 中关键元素的子元素顺序是否符合 ECMA-376（简化的定点校验）。"""
import sys, zipfile
from lxml import etree

W = '{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'

ORDER = {
    'pPr': ['pStyle', 'keepNext', 'keepLines', 'pageBreakBefore', 'framePr', 'widowControl',
            'numPr', 'suppressLineNumbers', 'pBdr', 'shd', 'tabs', 'suppressAutoHyphens',
            'kinsoku', 'wordWrap', 'overflowPunct', 'topLinePunct', 'autoSpaceDE', 'autoSpaceDN',
            'bidi', 'adjustRightInd', 'snapToGrid', 'spacing', 'ind', 'contextualSpacing',
            'mirrorIndents', 'suppressOverlap', 'jc', 'textDirection', 'textAlignment',
            'textboxTightWrap', 'outlineLvl', 'divId', 'cnfStyle', 'rPr', 'sectPr', 'pPrChange'],
    'rPr': ['rStyle', 'rFonts', 'b', 'bCs', 'i', 'iCs', 'caps', 'smallCaps', 'strike', 'dstrike',
            'outline', 'shadow', 'emboss', 'imprint', 'noProof', 'snapToGrid', 'vanish', 'webHidden',
            'color', 'spacing', 'w', 'kern', 'position', 'sz', 'szCs', 'highlight', 'u', 'effect',
            'bdr', 'shd', 'fitText', 'vertAlign', 'rtl', 'cs', 'em', 'lang', 'eastAsianLayout',
            'specVanish', 'oMath'],
    'tblPr': ['tblStyle', 'tblpPr', 'tblOverlap', 'bidiVisual', 'tblStyleRowBandSize',
              'tblStyleColBandSize', 'tblW', 'jc', 'tblCellSpacing', 'tblInd', 'tblBorders', 'shd',
              'tblLayout', 'tblCellMar', 'tblLook', 'tblCaption', 'tblDescription', 'tblPrChange'],
    'trPr': ['cnfStyle', 'divId', 'gridBefore', 'gridAfter', 'wBefore', 'wAfter', 'cantSplit',
             'trHeight', 'tblHeader', 'tblCellSpacing', 'jc', 'hidden', 'ins', 'del', 'trPrChange'],
    'tcPr': ['cnfStyle', 'tcW', 'gridSpan', 'hMerge', 'vMerge', 'tcBorders', 'shd', 'noWrap',
             'tcMar', 'textDirection', 'tcFitText', 'vAlign', 'hideMark', 'headers', 'cellIns',
             'cellDel', 'cellMerge', 'tcPrChange'],
}

bad = 0


def check(elem, path):
    global bad
    if elem.tag.split('}')[0] != W[:-1]:
        return
    name = etree.QName(elem).localname
    if name in ORDER:
        seq = ORDER[name]
        last = -1
        for ch in elem:
            cn = etree.QName(ch).localname
            if cn not in seq:
                print('  ?? unknown child %s in %s @%s' % (cn, name, path))
                continue
            idx = seq.index(cn)
            if idx < last:
                print('  !! order violation: <%s> after <%s> in <%s> @%s'
                      % (cn, seq[last], name, path))
                bad += 1
            last = idx
    for ch in elem:
        check(ch, path)


z = zipfile.ZipFile(sys.argv[1])
for part in ('word/document.xml', 'word/styles.xml', 'word/header1.xml',
             'word/footer1.xml', 'word/settings.xml'):
    try:
        data = z.read(part)
    except KeyError:
        continue
    root = etree.fromstring(data)
    check(root, part)
print('violations:', bad)
