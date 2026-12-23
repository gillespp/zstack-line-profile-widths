// Build an ImageJ line set (_lines.zip) from a CSV: Line_Label,Slice,X1,Y1,X2,Y2
// Argument: "csv=<file>;out=<file.zip>". The matching stack must be open.
a = split(getArgument(), ";");
rows = split(File.openAsString(substring(a[0], 4)), "\n");
roiManager("reset");
for (i = 1; i < rows.length; i++) {
  c = split(rows[i], ",");
  makeLine(parseFloat(c[2]), parseFloat(c[3]), parseFloat(c[4]), parseFloat(c[5]));
  Roi.setName(c[0]);
  if (nSlices > 1) Roi.setPosition(parseInt(c[1]));
  roiManager("add");
}
roiManager("save", substring(a[1], 4));
