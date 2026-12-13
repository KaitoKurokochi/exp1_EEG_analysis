// arrange_baseline_topo_alpha.jsx
// Adobe Illustrator ExtendScript
//
// Alpha-band baseline-sensitivity figure. One run creates THREE new RGB documents,
// one per dB baseline window (bl100 / bl200 / bl300). Each document contains:
//
//   Row 0 : time labels (0 ms ... 500 ms)
//   Row 1 : "Go"     label, then 11 topomaps + colorbar
//   Row 2 : "No-Go"  label, then 11 topomaps + colorbar
//
// Each document is saved as PDF ([High Quality Print] preset) to
//   result/additional_analysis/fig_baseline_topo/pdf/alpha_{bl}.pdf
// and left open (no .ai is saved).
//
// Source: result/additional_analysis/fig_baseline_topo/main/{go,nogo}_individual/
//   topo     : alpha_{bl100|bl200|bl300}_{NNN}ms.pdf   (NNN = 000, 050, ... 500)
//   colorbar : colorbar_alpha.pdf
//
// Usage: File > Scripts > Other Script ... > select this file
//   (no document needs to be open)

#target illustrator

(function () {

    try {

    // ------------------------------------------------------------------
    // 1.  Source folder
    // ------------------------------------------------------------------
    var BASE_DIR = "C:/Users/kaito/repos/exp1_EEG_analysis/result/additional_analysis/fig_baseline_topo/main";
    if (!(new Folder(BASE_DIR)).exists) {
        alert("Folder not found:\n" + BASE_DIR);
        return;
    }
    // PDF output folder (created if missing)
    var PDF_DIR = "C:/Users/kaito/repos/exp1_EEG_analysis/result/additional_analysis/fig_baseline_topo/pdf";
    var pdfFolder = new Folder(PDF_DIR);
    if (!pdfFolder.exists) { pdfFolder.create(); }

    // ------------------------------------------------------------------
    // 2.  Layout parameters (cm -> points; 1 cm = 28.3465 pt)
    // ------------------------------------------------------------------
    var PT            = 28.3465;
    var TOPO          = 2.96 * PT;   // topomap cell size (topo_cm_cb in MATLAB)
    var ROW_GAP       = 0.70 * PT;   // gap between bottom of a row and the next label
    var COL_GAP       = 0.30 * PT;   // horizontal gap between topomap columns
    var TIME_H        = 1.20 * PT;   // height of time-label row
    var PANEL_LABEL_H = 0.60 * PT;   // height of condition-label row
    var CB_GAP        = 0.30 * PT;   // gap between last column and colorbar
    var FONT_SIZE     = 18;          // pt

    // ------------------------------------------------------------------
    // 3.  Data definitions
    // ------------------------------------------------------------------
    var BL_TAGS  = ["bl100", "bl200", "bl300"];
    var CONDS    = ["go", "nogo"];
    var COND_LBL = ["Go", "No-Go"];
    var TIMES_MS = [0, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500];
    var NC = TIMES_MS.length;   // 11

    // ------------------------------------------------------------------
    // 4.  Fonts (Arial regular / bold)
    // ------------------------------------------------------------------
    var ARIAL_FONT = null, ARIAL_BOLD_FONT = null;
    var ffi, tmpName;
    for (ffi = 0; ffi < app.textFonts.length; ffi++) {
        tmpName = app.textFonts[ffi].name;
        if (tmpName === "ArialMT") { ARIAL_FONT = app.textFonts[ffi]; break; }
    }
    if (ARIAL_FONT === null) {
        for (ffi = 0; ffi < app.textFonts.length; ffi++) {
            tmpName = app.textFonts[ffi].name;
            if (tmpName.indexOf("Arial") === 0 && tmpName.indexOf("Bold") === -1 && tmpName.indexOf("Italic") === -1) {
                ARIAL_FONT = app.textFonts[ffi]; break;
            }
        }
    }
    for (ffi = 0; ffi < app.textFonts.length; ffi++) {
        tmpName = app.textFonts[ffi].name;
        if (tmpName === "Arial-BoldMT") { ARIAL_BOLD_FONT = app.textFonts[ffi]; break; }
    }
    if (ARIAL_BOLD_FONT === null) {
        for (ffi = 0; ffi < app.textFonts.length; ffi++) {
            tmpName = app.textFonts[ffi].name;
            if (tmpName.indexOf("Arial") === 0 && tmpName.indexOf("Bold") > -1 && tmpName.indexOf("Italic") === -1) {
                ARIAL_BOLD_FONT = app.textFonts[ffi]; break;
            }
        }
    }
    var boldFnt = (ARIAL_BOLD_FONT !== null) ? ARIAL_BOLD_FONT : ARIAL_FONT;

    // ------------------------------------------------------------------
    // 5.  One document per baseline
    // ------------------------------------------------------------------
    var bi, ci, ti, i;
    var doc, abRect, originX, originY, gridX, cbX, curY;
    var tlabel, tca, colCX, plabel, pca;
    var folderPath, cbFile, cbItem, rowH, rowTopY, rowCenterY, topoTopY;
    var x, item, fname, pad3, tfile, items, gb, minX, maxX, minY, maxY, pdfFile, pdfOpts;
    var placed_count = 0, cb_placed = 0, n_docs = 0;
    var missing = [];

    for (bi = 0; bi < BL_TAGS.length; bi++) {
        try {
            doc = app.documents.add(DocumentColorSpace.RGB, 2000, 2000);

            abRect  = doc.artboards[0].artboardRect;
            originX = abRect[0];
            originY = abRect[1];
            gridX   = originX;
            cbX     = gridX + NC * TOPO + (NC - 1) * COL_GAP + CB_GAP;
            curY    = originY;

            // ---- time labels ----
            for (ti = 0; ti < NC; ti++) {
                colCX  = gridX + ti * (TOPO + COL_GAP) + TOPO / 2;
                tlabel = doc.textFrames.add();
                tlabel.contents = TIMES_MS[ti] + " ms";
                tca = tlabel.textRange.characterAttributes;
                tca.size = FONT_SIZE;
                if (ARIAL_FONT !== null) { tca.textFont = ARIAL_FONT; }
                tlabel.position = [colCX - tlabel.width / 2, curY - (TIME_H - tlabel.height) / 2];
            }
            curY = curY - TIME_H;

            // ---- Go row, then No-Go row ----
            for (ci = 0; ci < CONDS.length; ci++) {
                folderPath = BASE_DIR + "/" + CONDS[ci] + "_individual";

                // condition label (bold, left-aligned)
                plabel = doc.textFrames.add();
                plabel.contents = COND_LBL[ci];
                pca = plabel.textRange.characterAttributes;
                pca.size = FONT_SIZE;
                if (boldFnt !== null) { pca.textFont = boldFnt; }
                plabel.position = [gridX, curY - PANEL_LABEL_H / 2 + plabel.height / 2];
                curY = curY - PANEL_LABEL_H;

                // colorbar first, to measure the row height
                rowTopY = curY;
                cbFile  = new File(folderPath + "/colorbar_alpha.pdf");
                cbItem  = null;
                if (cbFile.exists) {
                    cbItem = doc.placedItems.add();
                    cbItem.file = cbFile;
                    cbItem.position = [cbX, rowTopY];   // temporary
                    cb_placed++;
                } else {
                    missing.push(CONDS[ci] + "/colorbar_alpha.pdf");
                }
                rowH       = (cbItem !== null) ? cbItem.height : TOPO;
                rowCenterY = rowTopY - rowH / 2;
                topoTopY   = rowCenterY + TOPO / 2;
                if (cbItem !== null) {
                    cbItem.position = [cbX, rowCenterY + cbItem.height / 2];
                }

                // topomap cells
                for (ti = 0; ti < NC; ti++) {
                    pad3  = ("000" + TIMES_MS[ti]).slice(-3);
                    fname = "alpha_" + BL_TAGS[bi] + "_" + pad3 + "ms.pdf";
                    x     = gridX + ti * (TOPO + COL_GAP);
                    tfile = new File(folderPath + "/" + fname);
                    if (tfile.exists) {
                        item = doc.placedItems.add();
                        item.file = tfile;
                        item.resize((TOPO / item.width) * 100, (TOPO / item.height) * 100);
                        item.position = [x, topoTopY];
                        placed_count++;
                    } else {
                        missing.push(CONDS[ci] + "/" + fname);
                    }
                }

                curY = curY - rowH;
                if (ci < CONDS.length - 1) { curY = curY - ROW_GAP; }
            }

            // ---- fit artboard to content ----
            items = doc.pageItems;
            minX = 1e18; maxX = -1e18; maxY = -1e18; minY = 1e18;
            for (i = 0; i < items.length; i++) {
                gb = items[i].geometricBounds;
                if (gb[0] < minX) { minX = gb[0]; }
                if (gb[1] > maxY) { maxY = gb[1]; }
                if (gb[2] > maxX) { maxX = gb[2]; }
                if (gb[3] < minY) { minY = gb[3]; }
            }
            doc.artboards[0].artboardRect = [minX, maxY, maxX, minY];
            // ---- save as PDF ([High Quality Print] preset); the document stays open ----
            pdfFile = new File(pdfFolder.fullName + "/alpha_" + BL_TAGS[bi] + ".pdf");
            pdfOpts = new PDFSaveOptions();
            pdfOpts.viewAfterSaving = false;
            try {
                pdfOpts.pDFPreset = "[High Quality Print]";
            } catch (ePreset) {
                pdfOpts.pDFPreset = "[\u9ad8\u54c1\u8cea\u5370\u5237]";
            }
            doc.saveAs(pdfFile, pdfOpts);
            n_docs++;

        } catch (e) {
            alert("Error in " + BL_TAGS[bi] + ":\n" + e.message + "\nLine: " + e.line);
        }
    }

    // ------------------------------------------------------------------
    // 6.  Report
    // ------------------------------------------------------------------
    var msg = "PDF folder: " + pdfFolder.fullName + "\n\n" + "Alpha figure: Done.\n\n" +
              "Documents created   : " + n_docs       + " / 3 (bl100, bl200, bl300)\n" +
              "Topomap PDFs placed : " + placed_count + " (expected 66)\n" +
              "Colorbar PDFs placed: " + cb_placed    + " (expected 6)";
    if (missing.length > 0) {
        msg += "\n\nMissing files (" + missing.length + "):\n" + missing.slice(0, 10).join("\n");
        if (missing.length > 10) { msg += "\n..."; }
    }
    alert(msg);

    } catch (eFatal) {
        alert("Fatal error:\n" + eFatal.message + "\nLine: " + eFatal.line);
    }

})();
