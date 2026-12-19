// arrange_erp_5blocks.jsx
// Adobe Illustrator ExtendScript
//
// Arrange the ERP CBPT panels of the 5-block ICA analysis (Go and No-Go trials) in one document.
// Panels are made by src/additional_analysis/fig_erp_cbpt_5blocks.m.
//
// Layout (one bordered box per condition, boxes side by side):
//   [A: Go trials box]  [GAP_COND]  [B: No-Go trials box]
// Inside a box, one row per significant cluster in time order:
//   [ERP waveform | topomap]
//   ...
//   [legend (right-aligned)]
//
// Scaling:
//   ERP panels are scaled to ERP_W so that all rows align.
//   Topomaps are placed at natural size (topo_cm x topo_cm in the MATLAB script).
//   The legend and the labels are scaled by the same factor as the ERP panels.
//   All condition boxes get the same height as the Go box.
//
// Source folder: result/additional_analysis/fig_erp_cbpt_5blocks_ep1000/individual/

(function () {

    // ----------------------------------------------------------------
    // Helpers (function declarations must stay outside blocks in ES3)
    // ----------------------------------------------------------------
    // Grow the bounding box b = [minX, maxY, maxX, minY] by item geometric bounds
    function growBounds(b, item) {
        var g = item.geometricBounds;   // [left, top, right, bottom]
        if (g[0] < b[0]) { b[0] = g[0]; }
        if (g[1] > b[1]) { b[1] = g[1]; }
        if (g[2] > b[2]) { b[2] = g[2]; }
        if (g[3] < b[3]) { b[3] = g[3]; }
    }

    // Find a bold Arial font (null if not found)
    function findBoldFont() {
        var font = null;
        try {
            var fonts = app.textFonts;
            for (var fi = 0; fi < fonts.length; fi++) {
                if (fonts[fi].family === "Arial" && fonts[fi].style === "Bold") {
                    font = fonts[fi];
                    break;
                }
            }
            if (!font) { font = app.textFonts.getByName("Arial-BoldMT"); }
        } catch (e) {
            try { font = app.textFonts.getByName("ArialMT-Bold"); } catch (e2) { font = null; }
        }
        return font;
    }


    try {

        // ----------------------------------------------------------------
        // 1. Settings (edit here)
        // ----------------------------------------------------------------
        var SRC_PATH = "C:/Users/kaito/repos/exp1_EEG_analysis/result/additional_analysis/fig_erp_cbpt_5blocks_ep1000/individual";

        // Clusters of each condition, sorted by cluster onset time.
        // Tag = {cond}_{pos|neg}_{cluster number} (file names of the MATLAB output).
        var conditions = [
            { letter: "A", title: "Go trials",    tags: ["go_pos_1", "go_pos_5", "go_neg_2", "go_pos_2"] },
            { letter: "B", title: "No-Go trials", tags: ["nogo_pos_2", "nogo_neg_2"] }
        ];

        // 1 cm = 28.3465 pt
        var PT              = 28.3465;
        var ERP_W           = 10.0 * PT;   // ERP panel target width
        var TOPO_W          =  4.5 * PT;   // topomap width (= topo_cm in the MATLAB script)
        var TOPO_H          =  4.5 * PT;   // topomap height
        var GAP_COL         =  0.1 * PT;   // gap between ERP and topomap in a row
        var GAP_ROW         =  0.5 * PT;   // gap between rows
        var GAP_LEG         =  0.3 * PT;   // gap between the last row and the legend
        var PAD             =  0.8 * PT;   // padding inside the box (left, right, top)
        var PAD_BOTTOM      =  0.4 * PT;   // padding inside the box (bottom)
        var LABEL_AREA      =  1.0 * PT;   // height reserved for the label at the box top
        var LABEL_MARGIN    =  4;          // offset of the label from the box corner (pt)
        var GAP_COND        =  1.0 * PT;   // gap between condition boxes
        var OUTER_MARGIN    =  0.15 * PT;  // margin around all content (avoid border clipping)
        var FONT_SIZE_LABEL = 16;          // pt, must match font_sz in fig_erp_cbpt_5blocks.m
        var BOX_STROKE      = 2.0;         // pt

        var CONTENT_W = ERP_W + GAP_COL + TOPO_W;   // width of one row

        // ----------------------------------------------------------------
        // 2. Checks
        // ----------------------------------------------------------------
        var folder = new Folder(SRC_PATH);
        if (!folder.exists) {
            alert("Folder not found:\n" + folder.fullName);
            return;
        }
        if (app.documents.length === 0) {
            alert("No document is open. Please open an Illustrator document first.");
            return;
        }
        var doc = app.activeDocument;
        if (doc.documentColorSpace !== DocumentColorSpace.RGB) {
            if (confirm("Document is CMYK. Switch to RGB now?")) {
                app.executeMenuCommand("doc-color-rgb");
            } else {
                alert("Aborted. Switch to RGB manually and re-run.");
                return;
            }
        }

        // ----------------------------------------------------------------
        // 3. Place the panels
        // ----------------------------------------------------------------
        var boldFont       = findBoldFont();
        var ab             = doc.artboards[0].artboardRect;   // [left, top, right, bottom]
        var x0             = ab[0] + PAD;
        var y0             = ab[1];
        var nPlaced        = 0;
        var nMissing       = 0;
        var erpScaleFactor = 1.0;
        var scaleKnown     = false;
        var goBoxBottom    = null;   // bottom of the Go box (Illustrator: lower Y = further down)

        var ci, i, cond, tags, condX, curY, b, rowH, sc;
        var erpFile, erp, topoFile, topo, legFile, leg;

        for (ci = 0; ci < conditions.length; ci++) {
            try {
                cond  = conditions[ci];
                tags  = cond.tags;
                condX = x0 + ci * (CONTENT_W + 2 * PAD + GAP_COND);
                curY  = y0 - PAD;
                b     = [1e9, -1e9, -1e9, 1e9];   // [minX, maxY, maxX, minY] of this condition

                // ---- rows: ERP waveform + topomap ----
                for (i = 0; i < tags.length; i++) {
                    rowH = TOPO_H;   // fallback when the ERP file is missing

                    erpFile = new File(folder.fullName + "/" + tags[i] + "_erp.pdf");
                    if (erpFile.exists) {
                        erp      = doc.placedItems.add();
                        erp.file = erpFile;
                        sc       = (ERP_W / erp.width) * 100;
                        erp.resize(sc, sc);
                        rowH         = erp.height;
                        erp.position = [condX, curY];
                        if (!scaleKnown) { erpScaleFactor = sc / 100; scaleKnown = true; }
                        growBounds(b, erp);
                        nPlaced++;
                    } else {
                        nMissing++;
                    }

                    topoFile = new File(folder.fullName + "/" + tags[i] + "_topo.pdf");
                    if (topoFile.exists) {
                        topo          = doc.placedItems.add();
                        topo.file     = topoFile;
                        topo.position = [condX + ERP_W + GAP_COL, curY - (rowH - TOPO_H) / 2];
                        growBounds(b, topo);
                        nPlaced++;
                    } else {
                        nMissing++;
                    }

                    curY -= rowH + GAP_ROW;
                }

                // ---- legend (right-aligned below the last row) ----
                curY += GAP_ROW;
                curY -= GAP_LEG;
                legFile = new File(folder.fullName + "/legend.pdf");
                if (legFile.exists) {
                    leg      = doc.placedItems.add();
                    leg.file = legFile;
                    leg.resize(erpScaleFactor * 100, erpScaleFactor * 100);
                    leg.position = [condX + CONTENT_W - leg.width, curY];
                    growBounds(b, leg);
                    nPlaced++;
                } else {
                    nMissing++;
                }

                // ---- border box ----
                var labelSize = FONT_SIZE_LABEL * erpScaleFactor;
                var boxTop    = b[1] + PAD + LABEL_AREA;
                var boxLeft   = b[0] - PAD;
                var boxWidth  = (b[2] - b[0]) + 2 * PAD;
                var boxBottom = b[3] - PAD_BOTTOM;
                if (ci === 0) {
                    goBoxBottom = boxBottom;
                } else if (goBoxBottom !== null && goBoxBottom < boxBottom) {
                    boxBottom = goBoxBottom;   // same box height as the Go box
                }

                var borderRect = doc.pathItems.rectangle(boxTop, boxLeft, boxWidth, boxTop - boxBottom);
                borderRect.stroked = true;
                borderRect.filled  = false;
                var strokeCol = new RGBColor();
                strokeCol.red = 0; strokeCol.green = 0; strokeCol.blue = 0;
                borderRect.strokeColor = strokeCol;
                borderRect.strokeWidth = BOX_STROKE;

                // ---- panel letter (upper left) ----
                var letterItem = doc.textFrames.add();
                letterItem.contents = cond.letter;
                letterItem.textRange.characterAttributes.size = labelSize;
                if (boldFont) { letterItem.textRange.characterAttributes.textFont = boldFont; }
                letterItem.position = [boxLeft + LABEL_MARGIN, boxTop - LABEL_MARGIN];

                // ---- condition title (centered) ----
                var titleItem = doc.textFrames.add();
                titleItem.contents = cond.title;
                titleItem.textRange.characterAttributes.size = labelSize;
                if (boldFont) { titleItem.textRange.characterAttributes.textFont = boldFont; }
                titleItem.position = [(b[0] + b[2]) / 2 - titleItem.width / 2, boxTop - LABEL_MARGIN];
            } catch (eCond) {
                alert("Error in condition " + (ci + 1) + ":\n" + eCond.message + "\nLine: " + eCond.line);
            }
        }

        // ----------------------------------------------------------------
        // 4. Fit the artboard to all content
        // ----------------------------------------------------------------
        try {
            var all = doc.pageItems;
            var ext = [1e9, -1e9, -1e9, 1e9];
            var k;
            for (k = 0; k < all.length; k++) { growBounds(ext, all[k]); }
            doc.artboards[0].artboardRect = [
                ext[0] - OUTER_MARGIN, ext[1] + OUTER_MARGIN,
                ext[2] + OUTER_MARGIN, ext[3] - OUTER_MARGIN
            ];
        } catch (eAb) {
            alert("Error while fitting the artboard:\n" + eAb.message + "\nLine: " + eAb.line);
        }

        // ----------------------------------------------------------------
        // 5. Report
        // ----------------------------------------------------------------
        var msg = "Done. " + nPlaced + " items placed.";
        msg += "\nERP scale factor: " + erpScaleFactor.toFixed(3);
        msg += "\nLabel font size: " + (FONT_SIZE_LABEL * erpScaleFactor).toFixed(1) + " pt";
        if (nMissing > 0) {
            msg += "\n" + nMissing + " file(s) not found in:\n" + folder.fullName;
        }
        alert(msg);

    } catch (e) {
        alert(e.message + "\nLine: " + e.line);
    }

})();
