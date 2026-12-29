// arrange_occipital_alpha.jsx
// Adobe Illustrator ExtendScript
//
// Occipital alpha figure (main analysis). One run creates a new RGB document:
//
//   A                       B
//   [Go trials panel]       [No-Go trials panel]
//
// The panels are placed at 100 % (no scaling), so the 18 pt text of the MATLAB
// figures stays 18 pt. Each panel is drawn at 17 cm x 13 cm in MATLAB (fig_size in
// tfr3_occipital_alpha.m); exportgraphics crops the white margin, so the pdf is
// ~= 15.24 cm x 12.42 cm and the two panels side by side ~= 31 cm wide.
// The panels are embedded, the document is saved as PDF ([High Quality Print]
// preset) and left open (no .ai is saved).
//
// Source: result/analysis/preprocessing/tfr3_occipital_alpha/minami_bl464/figure/
//   occipital_alpha_go.pdf, occipital_alpha_nogo.pdf   (src/tfr/tfr3_occipital_alpha.m)
// Output: same folder, occipital_alpha_AB.pdf
//
// Usage: File > Scripts > Other Script ... > select this file
//   (no document needs to be open)

#target illustrator

(function () {

    try {

    // ------------------------------------------------------------------
    // 1.  Source files
    // ------------------------------------------------------------------
    var FIG_DIR  = "C:/Users/kaito/repos/exp1_EEG_analysis/result/analysis/preprocessing/tfr3_occipital_alpha/minami_bl464/figure";
    var FILES    = ["occipital_alpha_go.pdf", "occipital_alpha_nogo.pdf"];
    var LABELS   = ["A", "B"];
    var OUT_NAME = "occipital_alpha_AB.pdf";

    var fi, missing = [];
    for (fi = 0; fi < FILES.length; fi++) {
        if (!(new File(FIG_DIR + "/" + FILES[fi])).exists) { missing.push(FILES[fi]); }
    }
    if (missing.length > 0) {
        alert("Files not found in\n" + FIG_DIR + ":\n" + missing.join("\n") +
              "\n\nRun src/tfr/tfr3_occipital_alpha.m first.");
        return;
    }

    // ------------------------------------------------------------------
    // 2.  Layout parameters (cm -> points; 1 cm = 28.3465 pt)
    // ------------------------------------------------------------------
    var PT        = 28.3465;
    var PANEL_GAP = 0.50 * PT;   // horizontal gap between the two panels
    var LABEL_H   = 0.80 * PT;   // height of the label row above the panels
    var FONT_SIZE = 18;          // pt, same as the MATLAB figures
    var AB_MARGIN = 5;           // pt, artboard margin to prevent clipping

    // ------------------------------------------------------------------
    // 3.  Fonts (Arial Bold for the panel labels)
    // ------------------------------------------------------------------
    var ARIAL_FONT = null, ARIAL_BOLD_FONT = null;
    var tmpName;
    for (fi = 0; fi < app.textFonts.length; fi++) {
        tmpName = app.textFonts[fi].name;
        if (tmpName === "ArialMT") { ARIAL_FONT = app.textFonts[fi]; }
        if (tmpName === "Arial-BoldMT") { ARIAL_BOLD_FONT = app.textFonts[fi]; }
    }
    if (ARIAL_BOLD_FONT === null) {
        for (fi = 0; fi < app.textFonts.length; fi++) {
            tmpName = app.textFonts[fi].name;
            if (tmpName.indexOf("Arial") === 0 && tmpName.indexOf("Bold") > -1 && tmpName.indexOf("Italic") === -1) {
                ARIAL_BOLD_FONT = app.textFonts[fi]; break;
            }
        }
    }
    var boldFnt = (ARIAL_BOLD_FONT !== null) ? ARIAL_BOLD_FONT : ARIAL_FONT;

    // ------------------------------------------------------------------
    // 4.  Document, panels and labels
    // ------------------------------------------------------------------
    var doc, abRect, curX, topY, item, itemW, label, lca;
    var pi, i, items, gb, minX, maxX, minY, maxY, pdfFile, pdfOpts;
    var n_placed = 0;

    try {
        doc = app.documents.add(DocumentColorSpace.RGB, 2000, 2000);
        abRect = doc.artboards[0].artboardRect;
        curX = abRect[0];
        topY = abRect[1];

        for (pi = 0; pi < FILES.length; pi++) {
            // panel label (bold, left-aligned above the panel)
            label = doc.textFrames.add();
            label.contents = LABELS[pi];
            lca = label.textRange.characterAttributes;
            lca.size = FONT_SIZE;
            if (boldFnt !== null) { lca.textFont = boldFnt; }
            label.position = [curX, topY - LABEL_H / 2 + label.height / 2];

            // panel at 100 %, embedded
            item = doc.placedItems.add();
            item.file = new File(FIG_DIR + "/" + FILES[pi]);
            item.position = [curX, topY - LABEL_H];
            itemW = item.width;   // measured before embed (embed replaces the item with a group)
            item.embed();
            n_placed++;

            curX = curX + itemW + PANEL_GAP;
        }
    } catch (eLayout) {
        alert("Layout error:\n" + eLayout.message + "\nLine: " + eLayout.line);
        return;
    }

    // ------------------------------------------------------------------
    // 5.  Fit the artboard and save as PDF
    // ------------------------------------------------------------------
    try {
        items = doc.pageItems;
        minX = 1e18; maxX = -1e18; maxY = -1e18; minY = 1e18;
        for (i = 0; i < items.length; i++) {
            gb = items[i].geometricBounds;
            if (gb[0] < minX) { minX = gb[0]; }
            if (gb[1] > maxY) { maxY = gb[1]; }
            if (gb[2] > maxX) { maxX = gb[2]; }
            if (gb[3] < minY) { minY = gb[3]; }
        }
        doc.artboards[0].artboardRect = [minX - AB_MARGIN, maxY + AB_MARGIN, maxX + AB_MARGIN, minY - AB_MARGIN];

        pdfFile = new File(FIG_DIR + "/" + OUT_NAME);
        pdfOpts = new PDFSaveOptions();
        pdfOpts.viewAfterSaving = false;
        try {
            pdfOpts.pDFPreset = "[High Quality Print]";
        } catch (ePreset) {
            pdfOpts.pDFPreset = "[\u9ad8\u54c1\u8cea\u5370\u5237]";
        }
        doc.saveAs(pdfFile, pdfOpts);
    } catch (eSave) {
        alert("Save error:\n" + eSave.message + "\nLine: " + eSave.line);
        return;
    }

    alert("Occipital alpha figure: Done.\n\nPanels placed: " + n_placed + " / 2\n" +
          "Width: " + ((maxX - minX) / PT).toFixed(2) + " cm, height: " + ((maxY - minY) / PT).toFixed(2) + " cm\n" +
          "Saved: " + pdfFile.fsName);

    } catch (eFatal) {
        alert("Fatal error:\n" + eFatal.message + "\nLine: " + eFatal.line);
    }

})();
