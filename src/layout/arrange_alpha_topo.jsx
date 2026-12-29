// arrange_alpha_topo.jsx
// Adobe Illustrator ExtendScript
//
// Paper figure of the alpha CBPT (main analysis), made from arrange_topomaps.jsx (v5).
// One run creates a new RGB document:
//
//   "A" (upper-left, bold) + "Go trials" (centred, bold)
//   0 ms  50 ms  100 ms  ...  500 ms
//   Experienced
//   [T0] [T1] ... [T10]  [CB_grp]
//   Novice
//   [T0] [T1] ... [T10]  [CB_grp]
//   Experienced - Novice
//   [T0] [T1] ... [T10]  [CB_diff]     (asterisks: channels in a significant CBPT cluster)
//
//   No-Go box follows below with the same structure (panel letter "B").
//
// Input folder: result/analysis/preprocessing/tfr2_cbpt/minami_bl464/figure/individual/
//   (src/tfr/tfr4_fig_topo.m)
//   go_exp_NNNms.pdf, go_nov_NNNms.pdf, go_diff_NNNms.pdf   (NNN = 000..500)
//   nogo_exp_NNNms.pdf, nogo_nov_NNNms.pdf, nogo_diff_NNNms.pdf
//   colorbar_grp.pdf, colorbar_diff.pdf
// Output: result/analysis/preprocessing/tfr2_cbpt/minami_bl464/figure/alpha_topo.pdf
//   ([High Quality Print] preset; the document stays open, no .ai is saved)
//
// Usage: File > Scripts > Other Script ... > select this file
//   (no document needs to be open)

#target illustrator

(function () {

    // ------------------------------------------------------------------
    // 0.  Outer try-catch
    // ------------------------------------------------------------------
    try {

    // ------------------------------------------------------------------
    // 1.  Set source folder path
    // ------------------------------------------------------------------
    var FIG_DIR = "C:/Users/kaito/repos/exp1_EEG_analysis/result/analysis/preprocessing/tfr2_cbpt/minami_bl464/figure";
    var folder = new Folder(FIG_DIR + "/individual");
    if (!folder.exists) {
        alert("Folder not found:\n" + folder.fullName);
        return;
    }

    // ------------------------------------------------------------------
    // 2.  New RGB document (the topomap PDFs are DeviceRGB)
    // ------------------------------------------------------------------
    var doc = app.documents.add(DocumentColorSpace.RGB, 2000, 2000);

    // ------------------------------------------------------------------
    // 3.  Helper functions (outside inner try for ES3 compatibility)
    // ------------------------------------------------------------------

    var _doc = doc;
    var ARIAL_FONT      = null;   // set in main layout section after font search
    var ARIAL_BOLD_FONT = null;   // set in main layout section after font search

    // Place a PDF at (x, topY). Scale to targetW x targetH if given.
    function placePDF(filePath, x, topY, targetW, targetH) {
        var file = new File(filePath);
        if (!file.exists) { return null; }
        var item  = _doc.placedItems.add();
        item.file = file;
        if (targetW !== undefined && targetH !== undefined) {
            item.resize((targetW / item.width) * 100, (targetH / item.height) * 100);
        }
        item.position = [x, topY];
        return item;
    }

    // Draw a border-only rectangle.
    function drawRect(left, top, width, height, lw) {
        var r = _doc.pathItems.rectangle(top, left, width, height);
        r.filled      = false;
        r.stroked     = true;
        r.strokeWidth = lw;
        var c = new RGBColor();
        c.red = 0; c.green = 0; c.blue = 0;
        r.strokeColor = c;
        return r;
    }

    // Add a text frame centred at (cx, cy). Pass useBold=true for Arial Bold.
    function addText(str, fontSize, cx, cy, useBold) {
        var tf = _doc.textFrames.add();
        tf.contents = str;
        var ca = tf.textRange.characterAttributes;
        ca.size = fontSize;
        var fnt = (useBold && ARIAL_BOLD_FONT !== null) ? ARIAL_BOLD_FONT : ARIAL_FONT;
        if (fnt !== null) { ca.textFont = fnt; }
        tf.position = [cx - tf.width / 2, cy + tf.height / 2];
        return tf;
    }

    // Add a text frame left-aligned: left edge at lx, vertically centred at cy.
    // Pass useBold=true to use Arial Bold when available.
    function addLeftText(str, fontSize, lx, cy, useBold) {
        var tf = _doc.textFrames.add();
        tf.contents = str;
        var ca = tf.textRange.characterAttributes;
        ca.size = fontSize;
        var fnt = (useBold && ARIAL_BOLD_FONT !== null) ? ARIAL_BOLD_FONT : ARIAL_FONT;
        if (fnt !== null) { ca.textFont = fnt; }
        tf.position = [lx, cy + tf.height / 2];
        return tf;
    }

    // ------------------------------------------------------------------
    // 4.  Main layout
    // ------------------------------------------------------------------
    try {

        // ---- layout parameters (cm -> points;  1 cm = 28.3465 pt) ----
        var PT           = 28.3465;
        var TOPO         = 2.96  * PT;   // topomap cell size (must match topo_cm in MATLAB)
        var FONT_SIZE        = 18;            // unified font size for all text (pt)
        var COND_H           = 0.80  * PT;   // "Go" / "No-Go" label row height
        var TIME_H           = 0.80  * PT;   // time-label row height
        var TIME_BOTTOM_GAP  = 0.30  * PT;   // extra space below time labels
        var GRP_LABEL_H      = 0.80  * PT;   // group label row height
        var TOPO_GAP         = 0.30  * PT;   // horizontal gap between topo cells in a row
        var ROW_GAP          = 0.70  * PT;   // vertical gap between topo row and next group label
        var BOX_PAD      = 0.40  * PT;   // inner padding
        var BOX_LW       = 1.5;          // border line width (pt)
        var SECTION_GAP  = 0.70  * PT;   // vertical gap between Go and No-Go boxes
        var PAD_OUTER    = 0.40  * PT;   // outer figure margin
        var CB_GAP       = 0.30  * PT;   // horizontal gap between topo grid and colorbar

        // Colorbar PDF dimensions (must match the color bar section of tfr4_fig_topo.m)
        //   CB_PDF_W: pad_l(0.20)+cb_w(0.40)+tick(1.30)+label_w(0.90)+pad_r(0.20) = 3.00 cm
        //   The pdf is printed at the full figure size (no cropping), so the bar sits
        //   CB_PAD_V (= eff_pad_v_cm in MATLAB) above the pdf bottom:
        //     eff_pad_v_cm = max(pad_v_cm = 0.30, lbl_half_cm - topo_cm / 2),
        //     lbl_half_cm = nchars * (18 * 0.60 / 28.3465) / 2
        //   "Power (dB)"       10 chars -> 0.425 cm
        //   "\DeltaPower (dB)"  11 chars -> 0.615 cm
        //   Bar centre from the pdf top = height - CB_PAD_V - TOPO / 2
        var CB_PDF_W      = 3.00  * PT;
        var CB_PAD_V_GRP  = 0.425 * PT;   // must match eff_pad_v_cm of colorbar_grp in MATLAB
        var CB_PAD_V_DIFF = 0.615 * PT;   // must match eff_pad_v_cm of colorbar_diff in MATLAB
        // Map rows [exp, nov, diff] to their colorbar bottom-pad values:
        var CB_PAD_V_BY_ROW = [CB_PAD_V_GRP, CB_PAD_V_GRP, CB_PAD_V_DIFF];

        // ---- find Arial Regular and Arial Bold --------------------------------
        var ffi, tmpName;
        ARIAL_FONT = null;
        for (ffi = 0; ffi < app.textFonts.length; ffi++) {
            tmpName = app.textFonts[ffi].name;
            if (tmpName === "ArialMT") { ARIAL_FONT = app.textFonts[ffi]; break; }
        }
        if (ARIAL_FONT === null) {
            for (ffi = 0; ffi < app.textFonts.length; ffi++) {
                tmpName = app.textFonts[ffi].name;
                if (tmpName.indexOf("Arial") === 0 && tmpName.indexOf("Bold") === -1 && tmpName.indexOf("Italic") === -1) {
                    ARIAL_FONT = app.textFonts[ffi];
                    break;
                }
            }
        }
        ARIAL_BOLD_FONT = null;
        for (ffi = 0; ffi < app.textFonts.length; ffi++) {
            tmpName = app.textFonts[ffi].name;
            if (tmpName === "Arial-BoldMT") { ARIAL_BOLD_FONT = app.textFonts[ffi]; break; }
        }
        if (ARIAL_BOLD_FONT === null) {
            for (ffi = 0; ffi < app.textFonts.length; ffi++) {
                tmpName = app.textFonts[ffi].name;
                if (tmpName.indexOf("Arial") === 0 && tmpName.indexOf("Bold") > -1 && tmpName.indexOf("Italic") === -1) {
                    ARIAL_BOLD_FONT = app.textFonts[ffi];
                    break;
                }
            }
        }

        // ---- data definitions -----------------------------------------
        var COND_KEYS     = ["go",    "nogo"];
        var COND_TITLES   = ["Go trials",    "No-Go trials"];
        var PANEL_LETTERS = ["A", "B"];
        var GRP_KEYS      = ["exp",   "nov",    "diff"];
        // GRP_NAMES: row labels without panel letters (A/B placed separately at box upper-left)
        var GRP_NAMES     = ["Experienced", "Novice", "Experienced - Novice"];
        var CB_NAMES    = ["colorbar_grp", "colorbar_grp", "colorbar_diff"];
        var TIMES_MS    = [0, 50, 100, 150, 200, 250, 300, 350, 400, 450, 500];

        var NC = TIMES_MS.length;   // 11 time points = columns
        var NR = GRP_KEYS.length;   //  3 groups = rows per section

        // Row heights = colorbar PDF heights (MediaBox, pt), measured from the generated files:
        //   colorbar_grp.pdf:  [0 0 85 117] -> 117 pt
        //   colorbar_diff.pdf: [0 0 85 127] -> 127 pt
        var CB_ROW_H_GRP  = 117;   // pt -- update if the pdf is regenerated with other sizes
        var CB_ROW_H_DIFF = 127;   // pt -- update if the pdf is regenerated with other sizes
        var CB_ROW_H_BY_ROW = [CB_ROW_H_GRP, CB_ROW_H_GRP, CB_ROW_H_DIFF];

        // ---- section dimensions ---------------------------------------
        // inner width  = 11 topo cols + 10 topo gaps + cb gap + colorbar width
        // inner height = cond + time + time_bottom_gap
        //              + 3*group_label + row_heights_sum + 2*row_gaps
        var SEC_INNER_W    = NC * TOPO + (NC - 1) * TOPO_GAP + CB_GAP + CB_PDF_W;
        var SEC_ROW_H_SUM  = CB_ROW_H_GRP + CB_ROW_H_GRP + CB_ROW_H_DIFF;
        var SEC_INNER_H    = COND_H + TIME_H + TIME_BOTTOM_GAP
                           + NR * GRP_LABEL_H + SEC_ROW_H_SUM
                           + (NR - 1) * ROW_GAP;
        var SEC_BOX_W   = SEC_INNER_W + 2 * BOX_PAD;
        var SEC_BOX_H   = SEC_INNER_H + 2 * BOX_PAD;

        // ---- artboard size --------------------------------------------
        var totalW = PAD_OUTER + SEC_BOX_W + PAD_OUTER;
        var totalH = PAD_OUTER + 2 * SEC_BOX_H + SECTION_GAP + PAD_OUTER;

        var abRect  = doc.artboards[0].artboardRect;
        var originX = abRect[0];
        var originY = abRect[1];

        doc.artboards[0].artboardRect = [
            originX, originY,
            originX + totalW, originY - totalH
        ];

        // x-left of topo grid (same for all sections)
        var topoGridLeft = originX + PAD_OUTER + BOX_PAD;
        // x-left of colorbar column (after all topo cols + inter-col gaps)
        var cbLeft       = topoGridLeft + NC * TOPO + (NC - 1) * TOPO_GAP + CB_GAP;

        // ---- declare loop variables upfront (ES3 best practice) -------
        var ci, ri, ti, i;
        var boxTop, boxLeft;
        var curY, timeCY, colCX;
        var rowTopY, rowCenterY, topoTopY, rowH;
        var t_ms, pad3, fname, x, item;
        var cbPath, cbItem;
        var placed_count, missing;
        var items, minX, maxX, minY, maxY, gb;

        placed_count = 0;
        missing      = [];

        // ---- section boxes (ci=0: Go on top, ci=1: No-Go below) ------
        for (ci = 0; ci < 2; ci++) {
            boxTop  = originY - PAD_OUTER - ci * (SEC_BOX_H + SECTION_GAP);
            boxLeft = originX + PAD_OUTER;

            drawRect(boxLeft, boxTop, SEC_BOX_W, SEC_BOX_H, BOX_LW);

            // curY walks downward from the top inner edge of the box
            curY = boxTop - BOX_PAD;

            // 1. Panel letter (upper-left inside box, bold) + condition label (centred, bold)
            addLeftText(PANEL_LETTERS[ci], FONT_SIZE, boxLeft + BOX_PAD + 4, curY - COND_H / 2, true);
            addText(COND_TITLES[ci], FONT_SIZE, boxLeft + SEC_BOX_W / 2, curY - COND_H / 2, true);
            curY = curY - COND_H;

            // 2. Time labels (one per topo column) -- centred above each column
            timeCY = curY - TIME_H / 2;
            for (ti = 0; ti < NC; ti++) {
                colCX = topoGridLeft + ti * (TOPO + TOPO_GAP) + TOPO / 2;
                addText(TIMES_MS[ti] + " ms", FONT_SIZE, colCX, timeCY);
            }
            curY = curY - TIME_H;
            curY = curY - TIME_BOTTOM_GAP;

            // 3. Group rows (Experienced / Novice / Difference)
            for (ri = 0; ri < NR; ri++) {
                // group label -- left-aligned
                addLeftText(GRP_NAMES[ri], FONT_SIZE, topoGridLeft, curY - GRP_LABEL_H / 2, true);
                curY = curY - GRP_LABEL_H;

                // --- Step 1: place colorbar first to measure actual row height ---
                // Row height = colorbar PDF height (taller than TOPO).
                // Topo cells are then centred vertically inside this row.
                rowTopY = curY;
                cbPath  = folder.fullName + "/" + CB_NAMES[ri] + ".pdf";
                cbItem  = placePDF(cbPath, cbLeft, rowTopY);   // temporary position
                if (cbItem !== null) {
                    rowH = cbItem.height;
                } else {
                    rowH = CB_ROW_H_BY_ROW[ri];   // fallback: use estimated height
                    missing.push(CB_NAMES[ri] + ".pdf");
                }

                // Row metrics: topo cells centred on the colour bar (not on the pdf centre)
                rowCenterY = rowTopY - (rowH - CB_PAD_V_BY_ROW[ri] - TOPO / 2);
                topoTopY   = rowCenterY + TOPO / 2;        // top of topo cell (centred in row)

                // --- Step 2: place topo cells centred in the row ---
                for (ti = 0; ti < NC; ti++) {
                    t_ms  = TIMES_MS[ti];
                    pad3  = ("000" + t_ms).slice(-3);
                    fname = COND_KEYS[ci] + "_" + GRP_KEYS[ri] + "_" + pad3 + "ms.pdf";
                    x     = topoGridLeft + ti * (TOPO + TOPO_GAP);
                    item  = placePDF(folder.fullName + "/" + fname, x, topoTopY, TOPO, TOPO);
                    if (item !== null) { placed_count = placed_count + 1; } else { missing.push(fname); }
                }

                // --- Step 3: colorbar top = row top (its bar centre is rowCenterY) ---
                if (cbItem !== null) {
                    cbItem.position = [cbLeft, rowTopY];
                }

                // Advance cursor by the full colorbar row height
                curY = curY - rowH;

                // gap between groups (not after the last group)
                if (ri < NR - 1) { curY = curY - ROW_GAP; }
            }
        }

        // ---- fit artboard to actual content + margin -----------------
        // Use geometricBounds (path only); add MARGIN so border strokes are not clipped.
        var MARGIN = 4;   // pt margin outside all content
        items = doc.pageItems;
        if (items.length > 0) {
            minX =  999999; maxX = -999999;
            maxY = -999999; minY =  999999;
            for (i = 0; i < items.length; i++) {
                gb = items[i].geometricBounds;
                if (gb[0] < minX) { minX = gb[0]; }
                if (gb[1] > maxY) { maxY = gb[1]; }
                if (gb[2] > maxX) { maxX = gb[2]; }
                if (gb[3] < minY) { minY = gb[3]; }
            }
            doc.artboards[0].artboardRect = [minX - MARGIN, maxY + MARGIN, maxX + MARGIN, minY - MARGIN];
        }

        // ---- save as PDF ([High Quality Print] preset); the document stays open ----
        var pdfFile = new File(FIG_DIR + "/alpha_topo.pdf");
        var pdfOpts = new PDFSaveOptions();
        pdfOpts.viewAfterSaving = false;
        try {
            pdfOpts.pDFPreset = "[High Quality Print]";
        } catch (ePreset) {
            pdfOpts.pDFPreset = "[\u9ad8\u54c1\u8cea\u5370\u5237]";
        }
        doc.saveAs(pdfFile, pdfOpts);

        // ---- final report --------------------------------------------
        var msg = "Done.\n\nSaved: " + pdfFile.fsName + "\n\n" +
                  "Topomap PDFs placed : " + placed_count + " (expected 66)\n" +
                  "Missing files       : " + missing.length;
        if (missing.length > 0) {
            msg += "\n\nMissing (" + missing.length + "):\n";
            msg += missing.slice(0, 10).join("\n");
            if (missing.length > 10) { msg += "\n..."; }
        }
        alert(msg);

    } catch (e) {
        alert("Script error (layout):\n" + e.message + "\n\nLine: " + e.line);
    }

    } catch (eFatal) {
        alert("Fatal script error:\n" + eFatal.message + "\n\nLine: " + eFatal.line);
    }

})();
