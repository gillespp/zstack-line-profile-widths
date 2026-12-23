// Z-Stack Multi-Profile Peak Analysis Macro
// Version 1.1 - Modified for 12 fixed profile lines with automatic labeling
// This macro draws 12 profile lines on a z-stack image with predefined labels,
// analyzes peaks in each profile, and saves all results to a single CSV file

macro "Z-Stack Multi-Profile Analysis with Peak Detection" {
  if (nImages==0) {
    showMessage("Error", "No images open");
    exit();
  }
  
  dir = getDirectory("Choose output directory");
  title = getTitle();
  print("Processing Z-Stack: " + title);
  
  // Fixed number of profile lines and predefined labels
  numLines = 12;
  lineLabels = newArray("C1R1", "C1R2", "C1R3", "C2R1", "C2R2", "C2R3", 
                       "C3R1", "C3R2", "C3R3", "C4R1", "C4R2", "C4R3");
  
  // Ask user for output options only
  Dialog.create("Output Options");
  Dialog.addCheckbox("Include individual profile data files", true);
  Dialog.addCheckbox("Include individual profile plots", true);
  Dialog.addCheckbox("Include peak plots", true);
  Dialog.show();
  
  saveIndividualData = Dialog.getCheckbox();
  saveIndividualPlots = Dialog.getCheckbox();
  savePeakPlots = Dialog.getCheckbox();

  // Create a single CSV file for all width measurements
  allPeaksData = "Line_Label,Peak_Number,Position,Height,FWHM,Baseline_Width\n";
  
  // We'll use string concatenation to store all profile data, since ImageJ doesn't support arrays of arrays
  allProfilesStr = "";
  
  // Get pixel size and unit
  unit = "";
  pixelWidth = 1.0;
  pixelHeight = 1.0;
  getPixelSize(unit, pixelWidth, pixelHeight);
  
  // If no calibration is set, assume pixels
  if (unit == "pixel" || unit == "") {
    unit = "pixels";
    pixelWidth = 1.0;
  }
  
  // Loop through each profile line
  for (lineIndex=0; lineIndex<numLines; lineIndex++) {
    // Use predefined label
    lineLabel = lineLabels[lineIndex];
    
    print("Drawing profile line: " + lineLabel);
    
    setTool("line");
    waitForUser("Line " + (lineIndex+1) + "/" + numLines + ": " + lineLabel, 
                "Draw a line on the image, then click OK");
    
    // Declare variables before using getLine
    x1 = 0; 
    y1 = 0; 
    x2 = 0; 
    y2 = 0; 
    lineWidth = 0;
    
    // Get line coordinates and profile
    getLine(x1, y1, x2, y2, lineWidth);
    
    // Check if a valid line was drawn
    if (x1==x2 && y1==y2) {
      showMessage("Warning", "No line or invalid line detected. Please try again.");
      lineIndex--; // Retry this line
      continue;
    }
    
    profile = getProfile();
    
    // Calculate the distance in microns for each point
    lineLength = Math.sqrt((x2-x1)*(x2-x1) + (y2-y1)*(y2-y1));
    
    // Calculate distance for each profile point
    x = newArray(profile.length); // distance values
    y = newArray(profile.length); // intensity values
    for (j=0; j<profile.length; j++) {
      x[j] = j * lineLength * pixelWidth / (profile.length - 1);
      y[j] = profile[j];
    }
    
    // Store this profile data as a string for later analysis
    // Format: lineIndex|label|x1,x2,...|y1,y2,...|
    profileXString = "";
    profileYString = "";
    for (j=0; j<x.length; j++) {
      profileXString = profileXString + x[j] + ",";
      profileYString = profileYString + y[j] + ",";
    }
    // Remove last comma
    if (lengthOf(profileXString) > 0) profileXString = substring(profileXString, 0, lengthOf(profileXString)-1);
    if (lengthOf(profileYString) > 0) profileYString = substring(profileYString, 0, lengthOf(profileYString)-1);
    
    // Store in the combined string
    allProfilesStr = allProfilesStr + lineIndex + "|" + lineLabel + "|" + profileXString + "|" + profileYString + "\n";
    
    // Save individual profile data to CSV if requested
    if (saveIndividualData) {
      profileData = "Distance_" + unit + "\tGray_Value\tLine_Label\n";
      for (j=0; j<profile.length; j++) {
        profileData = profileData + x[j] + "\t" + y[j] + "\t" + lineLabel + "\n";
      }
      
      outputFile = dir + title + "_" + lineLabel + "_profile.csv";
      File.saveString(profileData, outputFile);
      print("Saved profile data to: " + outputFile);
    }
    
    // Create and save a plot of the profile if requested
    if (saveIndividualPlots) {
      Plot.create("Profile of " + title + " - " + lineLabel, "Distance (" + unit + ")", "Intensity");
      Plot.add("Line", x, y);
      Plot.show();
      
      // Save the plot
      wait(500); // Wait to ensure plot is fully rendered
      plotImage = getImageID();
      saveAs("PNG", dir + title + "_" + lineLabel + "_profile_plot.png");
      selectImage(plotImage);
      close();
    }
    
    //-------------------------
    // Begin Peak Analysis
    //-------------------------
    print("Beginning peak analysis for " + lineLabel);
    
    // Smooth the data slightly to reduce noise for peak detection
    smoothedY = smoothData(y, 3);
    
    // Find peaks in the profile using improved algorithm
    print("Finding peaks...");
    peaks = findPeaksImproved(smoothedY, x);
    print("Found " + peaks.length + " peaks in " + lineLabel);
    
    // If peaks are found, measure widths and add to results
    if (peaks.length > 0) {
      print("Measuring peak widths...");
      
      // Create a plot with marked peaks if requested
      if (savePeakPlots) {
        Plot.create("Peaks in " + title + " - " + lineLabel, "Distance (" + unit + ")", "Intensity");
        Plot.add("Line", x, y);
        Plot.setColor("black");
      }
      
      for (p=0; p<peaks.length; p++) {
        peakPos = peaks[p];
        peakX = x[peakPos];  // Get the actual distance value
        peakHeight = y[peakPos];
        
        // Calculate FWHM using the actual x-values
        fwhm = measurePeakWidth(x, y, peakPos);
        
        // Extract segment of data around the peak for baseline width calculation
        leftBound = Math.max(0, peakPos - 30);
        rightBound = Math.min(y.length - 1, peakPos + 30);
        
        segmentY = Array.slice(y, leftBound, rightBound + 1);
        segmentX = Array.slice(x, leftBound, rightBound + 1);
        
        // Calculate baseline width in distance units
        baselineWidth = measurePeakBaselineWidth(segmentX, segmentY, peakPos - leftBound);
        
        // Add to the combined results
        allPeaksData = allPeaksData + lineLabel + "," + (p+1) + "," + peakX + "," + 
                      peakHeight + "," + fwhm + "," + baselineWidth + "\n";
        
        print("Line " + lineLabel + ", Peak " + (p+1) + " at position " + peakX + " " + unit + 
              " with FWHM " + fwhm + " " + unit + " and baseline width " + baselineWidth + " " + unit);
        
        // Mark the peak on the plot if requested
        if (savePeakPlots) {
          Plot.setColor("red");
          Plot.drawLine(x[peakPos], 0, x[peakPos], y[peakPos]);
          Plot.setColor("blue");
          
          // If we have FWHM, mark it
          if (fwhm > 0) {
            // Calculate the half-height positions
            halfHeight = y[peakPos] / 2;
            
            // Find left half-maximum position (interpolated)
            leftIdx = peakPos;
            while (leftIdx > 0 && y[leftIdx] > halfHeight) {
              leftIdx--;
            }
            leftFwhmX = interpolateThresholdCrossing(x, y, leftIdx, leftIdx+1, halfHeight);
            
            // Find right half-maximum position (interpolated)
            rightIdx = peakPos;
            while (rightIdx < y.length - 1 && y[rightIdx] > halfHeight) {
              rightIdx++;
            }
            rightFwhmX = interpolateThresholdCrossing(x, y, rightIdx-1, rightIdx, halfHeight);
            
            // Draw FWHM line
            Plot.setColor("green");
            Plot.drawLine(leftFwhmX, halfHeight, rightFwhmX, halfHeight);
          }
          
          // Add peak number
          Plot.setColor("red");
          Plot.addText("Peak " + (p+1), x[peakPos] + (x[x.length-1] - x[0])/50, y[peakPos]);
        }
      }
      
      // Save the peak plot if requested
      if (savePeakPlots) {
        Plot.show();
        wait(500);
        peakPlotImage = getImageID();
        saveAs("PNG", dir + title + "_" + lineLabel + "_peaks_plot.png");
        selectImage(peakPlotImage);
        close();
      }
    }
  }
  
  // Create a combined profile plot for comparison
  Plot.create("Combined Profiles of " + title, "Distance (" + unit + ")", "Intensity");
  colors = newArray("blue", "red", "green", "magenta", "cyan", "yellow", "orange", "gray", "darkGray", "lightGray");
  
  // Parse stored profile data strings and add to plot
  maxYValue = 0;
  lines = split(allProfilesStr, "\n");
  
  for (i=0; i<lines.length; i++) {
    if (lengthOf(lines[i]) == 0) continue;  // Skip empty lines
    
    // Parse the line data
    parts = split(lines[i], "|");
    if (parts.length < 4) continue;  // Skip malformed lines
    
    lineIndex = parseInt(parts[0]);
    lineLabel = parts[1];
    xString = parts[2];
    yString = parts[3];
    
    // Parse x and y coordinates
    xValues = split(xString, ",");
    yValues = split(yString, ",");
    
    if (xValues.length == 0 || yValues.length == 0) continue;
    
    // Convert string arrays to numeric arrays
    x = newArray(xValues.length);
    y = newArray(yValues.length);
    for (j=0; j<xValues.length; j++) {
      x[j] = parseFloat(xValues[j]);
      if (j < yValues.length) {
        y[j] = parseFloat(yValues[j]);
        // Find maximum Y value for plot scaling
        if (y[j] > maxYValue) maxYValue = y[j];
      }
    }
    
    // Choose a color (cycle through available colors)
    colorIndex = lineIndex % colors.length;
    Plot.setColor(colors[colorIndex]);
    
    // Add to plot with label
    Plot.add("Line", x, y, lineLabels[lineIndex]);
  }
  
  // Add a legend
  Plot.addLegend("Line Labels");
  Plot.show();
  
  // Save the combined plot
  wait(500);
  combPlotImage = getImageID();
  saveAs("PNG", dir + title + "_combined_profiles.png");
  selectImage(combPlotImage);
  close();
  
  // Save all peak measurements to a single CSV file
  resultsFile = dir + title + "_all_peaks.csv";
  File.saveString(allPeaksData, resultsFile);
  print("Saved all peak measurements to: " + resultsFile);
  
  showMessage("Analysis Complete", "Processed " + numLines + " profile lines");
}

// Improved function to find peaks with better sensitivity and adjustable parameters
function findPeaksImproved(profile, xValues) {
  // Calculate noise level for adaptive thresholding
  noiseLevel = calculateNoiseLevel(profile);
  
  // Find range of values to set proper threshold
  minValue = profile[0];
  maxValue = profile[0];
  for (i=1; i<profile.length; i++) {
    if (profile[i] < minValue) minValue = profile[i];
    if (profile[i] > maxValue) maxValue = profile[i];
  }
  
  // Calculate adaptive threshold (start with 10% above the minimum)
  baseThreshold = minValue + (maxValue - minValue) * 0.1;
  threshold = Math.max(baseThreshold, minValue + noiseLevel * 3);
  
  print("Peak detection threshold: " + threshold);
  
  // Use smaller minimum distance between peaks for better sensitivity
  minDist = 5;
  
  // Temporary array to store potential peaks
  potentialPeaks = newArray(0);
  
  // First pass: find all local maxima
  for (i=2; i<profile.length-2; i++) {
    // Check if this point is higher than neighboring points
    if (profile[i] > profile[i-1] && profile[i] > profile[i+1] && profile[i] > threshold) {
      // Ensure it's a real peak by checking further neighbors
      if (profile[i] >= profile[i-2] && profile[i] >= profile[i+2]) {
        potentialPeaks = Array.concat(potentialPeaks, i);
      }
    }
  }
  
  print("Found " + potentialPeaks.length + " potential peaks before refinement");
  
  // Second pass: refine peaks and apply minimum distance
  peaks = newArray(0);
  if (potentialPeaks.length > 0) {
    // Add the first peak
    peaks = Array.concat(peaks, potentialPeaks[0]);
    
    // Process the rest, applying minimum distance
    for (i=1; i<potentialPeaks.length; i++) {
      peakIdx = potentialPeaks[i];
      
      // Check if we're far enough from the last detected peak
      addPeak = true;
      for (j=0; j<peaks.length; j++) {
        dist = abs(peakIdx - peaks[j]);
        
        // Calculate actual distance in x units
        actualDist = abs(xValues[peakIdx] - xValues[peaks[j]]);
        xRange = abs(xValues[xValues.length-1] - xValues[0]);
        
        // Use minimum distance as fraction of total range
        minActualDist = xRange * 0.03;  // 3% of total range as minimum distance
        
        if (dist < minDist || actualDist < minActualDist) {
          // If there are two peaks close together, keep the higher one
          if (profile[peakIdx] > profile[peaks[j]]) {
            // Replace the old peak with the new one
            peaks[j] = peakIdx;
          }
          addPeak = false;
          break;
        }
      }
      
      if (addPeak) {
        peaks = Array.concat(peaks, peakIdx);
      }
    }
    
    // Sort peaks by position (left to right)
    peaks = sortArray(peaks);
  }
  
  return peaks;
}

// Calculate noise level in the profile
function calculateNoiseLevel(data) {
  // Calculate first derivatives
  derivatives = newArray(data.length-1);
  for (i=0; i<data.length-1; i++) {
    derivatives[i] = abs(data[i+1] - data[i]);
  }
  
  // Sort and take median as noise level estimate
  sorted = Array.copy(derivatives);
  Array.sort(sorted);
  
  // Median of derivatives as noise level
  if (sorted.length % 2 == 0) {
    noiseLevel = (sorted[sorted.length/2] + sorted[sorted.length/2 - 1]) / 2;
  } else {
    noiseLevel = sorted[Math.floor(sorted.length/2)];
  }
  
  return noiseLevel;
}

// Function to sort an array (basic bubble sort)
function sortArray(arr) {
  sorted = Array.copy(arr);
  n = sorted.length;
  for (i=0; i<n-1; i++) {
    for (j=0; j<n-i-1; j++) {
      if (sorted[j] > sorted[j+1]) {
        // Swap
        temp = sorted[j];
        sorted[j] = sorted[j+1];
        sorted[j+1] = temp;
      }
    }
  }
  return sorted;
}

// Function to smooth data using moving average
function smoothData(data, windowSize) {
  smoothed = newArray(data.length);
  halfWindow = Math.floor(windowSize/2);
  
  for (i = 0; i < data.length; i++) {
    sum = 0;
    count = 0;
    for (j = i-halfWindow; j <= i+halfWindow; j++) {
      if (j >= 0 && j < data.length) {
        sum += data[j];
        count++;
      }
    }
    smoothed[i] = sum / count;
  }
  return smoothed;
}

// Function to measure peak width at half maximum using distance values
function measurePeakWidth(x, y, peakPos) {
  peakHeight = y[peakPos];
  halfHeight = peakHeight / 2;
  
  // Find left half-maximum position
  leftPos = peakPos;
  while (leftPos > 0 && y[leftPos] > halfHeight) {
    leftPos--;
  }
  
  // Interpolate for more accurate position
  leftX = interpolateThresholdCrossing(x, y, leftPos, leftPos+1, halfHeight);
  
  // Find right half-maximum position
  rightPos = peakPos;
  while (rightPos < y.length - 1 && y[rightPos] > halfHeight) {
    rightPos++;
  }
  
  // Interpolate for more accurate position
  rightX = interpolateThresholdCrossing(x, y, rightPos-1, rightPos, halfHeight);
  
  // Calculate full width at half maximum in actual distance units
  width = abs(rightX - leftX);
  return width;
}

// Improved function to measure peak baseline width
function measurePeakBaselineWidth(xVals, yVals, peakIdx) {
  if (yVals.length < 5) {
    print("Error: Not enough data points for baseline width calculation");
    return 0;
  }
  
  // Get the peak position and value
  peakValue = yVals[peakIdx];
  
  // Find local minima on left and right sides to define the peak boundaries
  leftMin = findLeftLocalMinimum(yVals, peakIdx);
  rightMin = findRightLocalMinimum(yVals, peakIdx);
  
  if (leftMin == -1 || rightMin == -1) {
    print("Warning: Could not find good peak boundaries");
    // Fallback method if we can't find good local minima
    return estimateBaselineWidthByThreshold(xVals, yVals, peakIdx);
  }
  
  // Get the baseline values at the left and right boundaries
  leftBaseline = yVals[leftMin];
  rightBaseline = yVals[rightMin];
  
  // Calculate a linear baseline between the two points
  baselineSlope = (rightBaseline - leftBaseline) / (xVals[rightMin] - xVals[leftMin]);
  
  // Calculate the peak height above this sloped baseline
  maxHeightAboveBaseline = 0;
  for (i = leftMin; i <= rightMin; i++) {
    // Calculate baseline value at this x position
    baselineVal = leftBaseline + baselineSlope * (xVals[i] - xVals[leftMin]);
    heightAboveBaseline = yVals[i] - baselineVal;
    if (heightAboveBaseline > maxHeightAboveBaseline) {
      maxHeightAboveBaseline = heightAboveBaseline;
    }
  }
  
  // Define a threshold for the width calculation
  // Use a percentage of the peak height above baseline
  threshold = 0.05 * maxHeightAboveBaseline;
  
  // Find the intersections of the peak with threshold above sloped baseline
  leftIdx = peakIdx;
  rightIdx = peakIdx;
  
  // Find left intersection
  while (leftIdx > leftMin) {
    baselineVal = leftBaseline + baselineSlope * (xVals[leftIdx] - xVals[leftMin]);
    if (yVals[leftIdx] - baselineVal < threshold) {
      break;
    }
    leftIdx--;
  }
  
  // Find right intersection
  while (rightIdx < rightMin) {
    baselineVal = leftBaseline + baselineSlope * (xVals[rightIdx] - xVals[leftMin]);
    if (yVals[rightIdx] - baselineVal < threshold) {
      break;
    }
    rightIdx++;
  }
  
  // Interpolate for more accurate positions
  leftX = interpolateThresholdCrossing(xVals, yVals, leftIdx, leftIdx+1, 
         leftBaseline + baselineSlope * (xVals[leftIdx] - xVals[leftMin]) + threshold);
  
  rightX = interpolateThresholdCrossing(xVals, yVals, rightIdx-1, rightIdx, 
          leftBaseline + baselineSlope * (xVals[rightIdx] - xVals[leftMin]) + threshold);
  
  // Calculate width
  width = abs(rightX - leftX);
  return width;
}

// Find the left local minimum from a peak position
function findLeftLocalMinimum(data, peakPos) {
  if (peakPos <= 1) return 0;
  
  // Look for a local minimum to the left of the peak
  for (i = peakPos-1; i > 1; i--) {
    // Check if this is a local minimum
    if (data[i] <= data[i-1] && data[i] <= data[i+1]) {
      return i;
    }
    
    // If we see a rising trend (next value is higher), 
    // we've gone past the minimum valley
    if (data[i-1] > data[i]) {
      return i;
    }
    
    // If we've gone down more than 50% from the peak,
    // consider this the boundary
    if (data[i] < data[peakPos] * 0.5) {
      return i;
    }
  }
  
  // If no good minimum found, return the leftmost point
  return 0;
}

// Find the right local minimum from a peak position
function findRightLocalMinimum(data, peakPos) {
  if (peakPos >= data.length-2) return data.length-1;
  
  // Look for a local minimum to the right of the peak
  for (i = peakPos+1; i < data.length-1; i++) {
    // Check if this is a local minimum
    if (data[i] <= data[i-1] && data[i] <= data[i+1]) {
      return i;
    }
    
    // If we see a rising trend, we've gone past the minimum valley
    if (data[i+1] > data[i]) {
      return i;
    }
    
    // If we've gone down more than 50% from the peak,
    // consider this the boundary
    if (data[i] < data[peakPos] * 0.5) {
      return i;
    }
  }
  
  // If no good minimum found, return the rightmost point
  return data.length-1;
}

// Estimate baseline width using a threshold approach
function estimateBaselineWidthByThreshold(xVals, yVals, peakPos) {
  // Find min and max in the data
  minVal = yVals[0];
  maxVal = yVals[0];
  for (i = 1; i < yVals.length; i++) {
    if (yVals[i] < minVal) minVal = yVals[i];
    if (yVals[i] > maxVal) maxVal = yVals[i];
  }
  
  // Use 5% above minimum as the threshold
  threshold = minVal + 0.05 * (maxVal - minVal);
  
  // Find left intersection
  leftIdx = peakPos;
  while (leftIdx > 0 && yVals[leftIdx] > threshold) {
    leftIdx--;
  }
  
  // Find right intersection
  rightIdx = peakPos;
  while (rightIdx < yVals.length-1 && yVals[rightIdx] > threshold) {
    rightIdx++;
  }
  
  // Interpolate for more accurate positions
  leftX = interpolateThresholdCrossing(xVals, yVals, leftIdx, leftIdx+1, threshold);
  rightX = interpolateThresholdCrossing(xVals, yVals, rightIdx-1, rightIdx, threshold);
  
  // Calculate width
  width = abs(rightX - leftX);
  return width;
}

// Interpolate to find where the data crosses a threshold
function interpolateThresholdCrossing(xVals, yVals, idx1, idx2, threshold) {
  if (idx1 < 0) return xVals[0];
  if (idx2 >= xVals.length) return xVals[xVals.length-1];
  
  y1 = yVals[idx1];
  y2 = yVals[idx2];
  x1 = xVals[idx1];
  x2 = xVals[idx2];
  
  // Ensure the indices are ordered correctly
  if (idx1 > idx2) {
    temp = idx1;
    idx1 = idx2;
    idx2 = temp;
    
    temp = y1;
    y1 = y2;
    y2 = temp;
    
    temp = x1;
    x1 = x2;
    x2 = temp;
  }
  
  // If values are the same, return the midpoint
  if (y1 == y2) return (x1 + x2) / 2;
  
  // Handle threshold outside the range
  if ((threshold < y1 && threshold < y2) || (threshold > y1 && threshold > y2)) {
    return (x1 + x2) / 2;  // Return midpoint if threshold is outside range
  }
  
  // Linear interpolation
  fraction = (threshold - y1) / (y2 - y1);
  
  // Safety check - ensure fraction is within range
  if (fraction < 0) fraction = 0;
  if (fraction > 1) fraction = 1;
  
  return x1 + fraction * (x2 - x1);
}