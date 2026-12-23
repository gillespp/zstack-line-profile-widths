"""Print version 1.1 with its dialogs replaced by saved lines, for unattended testing.
Only input and message calls change; the measurement code is untouched."""
import re
import sys

src, lines, out = sys.argv[1:4]
t = open(src, encoding="utf-8").read().replace("\r\n", "\n")


def sub(pattern, new, text, flags=0):
    text, n = re.subn(pattern, lambda m: new, text, flags=flags)
    assert n == 1, (pattern, n)
    return text


t = sub(r'getDirectory\("Choose output directory"\)', f'"{out}"; roiManager("reset"); '
        f'roiManager("open", "{lines}"); stackID = getImageID()', t)
t = sub(r"numLines = 12;", 'numLines = roiManager("count");', t)
t = sub(r"  Dialog\.create.*?Dialog\.show\(\);\n", "", t, re.S)
for v in ("saveIndividualData", "saveIndividualPlots", "savePeakPlots"):
    t = sub(rf"{v} = Dialog\.getCheckbox\(\);", f"{v} = false;", t)
t = sub(r'    setTool\("line"\);\n', "", t)
t = sub(r'waitForUser\(.*?"Draw a line on the image, then click OK"\);',
        'selectImage(stackID); roiManager("select", lineIndex);', t, re.S)
t = sub(r'  showMessage\("Analysis Complete".*?\);\n', "", t)
print(t)
