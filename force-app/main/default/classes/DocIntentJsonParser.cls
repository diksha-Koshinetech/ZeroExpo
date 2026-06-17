/**
 * Parses JSON schema and converts it to DocIntentDocument using the fluent DSL.
 * Uses iterative processing to avoid heap size exceptions with deeply nested structures.
 * The DSL streams HTML directly without building intermediate object trees.
 *
 * JSON Schema Format:
 * {
 *   "baseStyles": { ... },
 *   "nodes": [
 *     { "type": "section", "style": { ... }, "children": [...] },
 *     { "type": "heading", "value": "Title", "level": "H1", "style": { ... } },
 *     { "type": "paragraph", "value": "Text content", "style": { ... } },
 *     { "type": "table", "children": [
 *       { "type": "row", "children": [
 *         { "type": "cell", "value": "Cell content", "style": { ... } }
 *       ]}
 *     ]}
 *   ]
 * }
 */
public with sharing class DocIntentJsonParser {
  private static final Integer GRID_COLUMNS_PER_ROW = 12;
  private static final Decimal GRID_ROW_TOTAL_WIDTH = 100;
  private static final Decimal GRID_ROW_WIDTH_EPSILON = 0.05;
  private static final Pattern INLINE_LINK_PLACEHOLDER_PATTERN = Pattern.compile(
    '\\[(.*?)\\]'
  );
  private static final Set<String> STYLE_BUILDER_ONLY_KEYS = new Set<String>{
    'width-preset'
  };
  private static final String CACHE_PARTITION = 'local.DocIntentPdf';
  private static final Integer CACHE_TTL_SECS = 3600;
  // Guard against HTML documents that would individually exhaust the 1 MB partition
  private static final Integer CACHE_MAX_CHARS = 300000;

  /**
   * Converts JSON schema to PDF blob (base64 encoded for LWC)
   */
  @AuraEnabled
  public static String jsonToPdf(String jsonSchema) {
    String cacheKey = buildPdfCacheKey(jsonSchema);
    String cachedHtml = getHtmlFromCache(cacheKey);

    if (cachedHtml != null) {
      Long wall0 = System.currentTimeMillis();
      Long cpu0 = Limits.getCpuTime();
      Blob pdfBlob = Blob.toPdf(cachedHtml);
      String encoded = EncodingUtil.base64Encode(pdfBlob);
      Long wall1 = System.currentTimeMillis();
      Long cpu1 = Limits.getCpuTime();
      System.debug(
        '[PERF] CACHE HIT pdfEngine wall=' +
          (wall1 - wall0) +
          'ms cpu=' +
          (cpu1 - cpu0) +
          'ms'
      );
      return encoded;
    }

    // Cache miss — full pipeline
    Long wall0 = System.currentTimeMillis();
    Long cpu0 = Limits.getCpuTime();

    DocIntentDocument doc = jsonToDocument(jsonSchema);
    String html = doc.toHtml();

    Long wall1 = System.currentTimeMillis();
    Long cpu1 = Limits.getCpuTime();

    putHtmlInCache(cacheKey, html);

    Blob pdfBlob = Blob.toPdf(html);
    String encoded = EncodingUtil.base64Encode(pdfBlob);

    Long wall2 = System.currentTimeMillis();
    Long cpu2 = Limits.getCpuTime();

    System.debug(
      '[PERF] CACHE MISS jsonToDocument+buildHtml wall=' +
        (wall1 - wall0) +
        'ms cpu=' +
        (cpu1 - cpu0) +
        'ms'
    );
    System.debug(
      '[PERF] CACHE MISS pdfEngine+encode wall=' +
        (wall2 - wall1) +
        'ms cpu=' +
        (cpu2 - cpu1) +
        'ms'
    );
    System.debug(
      '[PERF] TOTAL wall=' + (wall2 - wall0) + 'ms cpu=' + (cpu2 - cpu0) + 'ms'
    );

    return encoded;
  }

  private static String buildPdfCacheKey(String jsonSchema) {
    return EncodingUtil.convertToHex(
      Crypto.generateDigest('MD5', Blob.valueOf(jsonSchema))
    );
  }

  private static String getHtmlFromCache(String key) {
    try {
      Cache.OrgPartition part = Cache.Org.getPartition(CACHE_PARTITION);
      return (String) part.get(key);
    } catch (Exception e) {
      return null;
    }
  }

  private static void putHtmlInCache(String key, String html) {
    if (String.isBlank(html) || html.length() > CACHE_MAX_CHARS) {
      return;
    }
    try {
      Cache.OrgPartition part = Cache.Org.getPartition(CACHE_PARTITION);
      part.put(key, html, CACHE_TTL_SECS);
    } catch (Exception e) {
      // Degrade gracefully if partition unavailable or quota exceeded
    }
  }

  public class PdfAttachmentLink {
    @AuraEnabled
    public String contentDocumentId { get; set; }
    @AuraEnabled
    public String contentVersionId { get; set; }
    @AuraEnabled
    public String fileName { get; set; }
    @AuraEnabled
    public String downloadUrl { get; set; }
    @AuraEnabled
    public Datetime createdDate { get; set; }
  }

  @AuraEnabled
  public static PdfAttachmentLink savePdfToRecord(
    String recordId,
    String fileName,
    String base64Pdf
  ) {
    if (String.isBlank(recordId)) {
      throw new AuraHandledException('recordId is required.');
    }
    if (String.isBlank(base64Pdf)) {
      throw new AuraHandledException('base64Pdf is required.');
    }

    String normalizedFileName = normalizePdfFileName(fileName);
    String title = stripPdfExtension(normalizedFileName);

    ContentVersion contentVersion = new ContentVersion();
    contentVersion.Title = title;
    contentVersion.PathOnClient = normalizedFileName;
    contentVersion.VersionData = EncodingUtil.base64Decode(base64Pdf);
    contentVersion.IsMajorVersion = true;
    contentVersion.FirstPublishLocationId = Id.valueOf(recordId);
    insert as user contentVersion;

    ContentVersion insertedVersion = [
      SELECT Id, ContentDocumentId, CreatedDate
      FROM ContentVersion
      WHERE Id = :contentVersion.Id
      WITH USER_MODE
      LIMIT 1
    ];

    PdfAttachmentLink result = new PdfAttachmentLink();
    result.contentVersionId = insertedVersion.Id;
    result.contentDocumentId = String.valueOf(
      insertedVersion.ContentDocumentId
    );
    result.fileName = normalizedFileName;
    result.downloadUrl = buildContentDocumentDownloadUrl(
      insertedVersion.ContentDocumentId
    );
    result.createdDate = insertedVersion.CreatedDate;
    return result;
  }

  @AuraEnabled(cacheable=true)
  public static List<PdfAttachmentLink> getRecordPdfAttachments(
    String recordId
  ) {
    List<PdfAttachmentLink> results = new List<PdfAttachmentLink>();
    if (String.isBlank(recordId)) {
      return results;
    }

    List<ContentDocumentLink> links = [
      SELECT
        ContentDocumentId,
        ContentDocument.Title,
        ContentDocument.FileType,
        ContentDocument.LatestPublishedVersionId,
        ContentDocument.CreatedDate
      FROM ContentDocumentLink
      WHERE LinkedEntityId = :recordId
      WITH USER_MODE
      ORDER BY ContentDocument.CreatedDate DESC
    ];

    for (ContentDocumentLink link : links) {
      if (link.ContentDocument == null) {
        continue;
      }
      if (link.ContentDocument.FileType != 'PDF') {
        continue;
      }

      PdfAttachmentLink item = new PdfAttachmentLink();
      item.contentDocumentId = String.valueOf(link.ContentDocumentId);
      item.contentVersionId = String.valueOf(
        link.ContentDocument.LatestPublishedVersionId
      );
      item.fileName = normalizePdfFileName(link.ContentDocument.Title + '.pdf');
      item.downloadUrl = buildContentDocumentDownloadUrl(
        link.ContentDocumentId
      );
      item.createdDate = link.ContentDocument.CreatedDate;
      results.add(item);
    }

    return results;
  }

  /**
   * Converts JSON schema to HTML string
   */
  @AuraEnabled
  public static String jsonToHtml(String jsonSchema) {
    DocIntentDocument doc = jsonToDocument(jsonSchema);
    return doc.toHtml();
  }

  private static String buildContentDocumentDownloadUrl(Id contentDocumentId) {
    if (contentDocumentId == null) {
      return null;
    }

    String baseUrl = URL.getOrgDomainUrl().toExternalForm();
    return baseUrl +
      '/sfc/servlet.shepherd/document/download/' +
      contentDocumentId;
  }

  private static String normalizePdfFileName(String fileName) {
    String normalized = String.isBlank(fileName)
      ? 'Document_Preview.pdf'
      : fileName.trim();

    normalized = normalized.replaceAll('[\\\\/:*?"<>|]+', '_');
    normalized = normalized.replaceAll('\\s+', '_');
    normalized = normalized.replaceAll('_+', '_');
    normalized = normalized.replaceAll('^_|_$', '');

    if (String.isBlank(normalized)) {
      normalized = 'Document_Preview.pdf';
    }

    if (!normalized.toLowerCase().endsWith('.pdf')) {
      normalized += '.pdf';
    }

    return normalized;
  }

  private static String stripPdfExtension(String fileName) {
    if (String.isBlank(fileName)) {
      return 'Document_Preview';
    }

    String normalized = fileName.trim();
    Integer lastDot = normalized.lastIndexOf('.');
    if (lastDot > 0) {
      return normalized.substring(0, lastDot);
    }

    return normalized;
  }

  /**
   * Converts JSON schema to DocIntentDocument
   */
  public static DocIntentDocument jsonToDocument(String jsonSchema) {
    Long pWall0 = System.currentTimeMillis();
    Long pCpu0 = Limits.getCpuTime();

    Map<String, Object> schema = (Map<String, Object>) JSON.deserializeUntyped(
      jsonSchema
    );

    Long pWall1 = System.currentTimeMillis();
    Long pCpu1 = Limits.getCpuTime();

    DocIntentDocument doc = DocIntentDocument.create();

    if (schema.containsKey('baseStyles')) {
      Map<String, Object> baseStylesData = (Map<String, Object>) schema.get(
        'baseStyles'
      );
      doc.withBaseStyles(new JsonBaseStyles(baseStylesData));
    }

    if (schema.containsKey('pageSetup')) {
      Map<String, Object> psData = (Map<String, Object>) schema.get(
        'pageSetup'
      );
      doc.withPageSetup(parsePageSetup(psData));
    }

    if (schema.containsKey('header')) {
      List<Object> headerNodes = (List<Object>) schema.get('header');
      if (!headerNodes.isEmpty()) {
        doc.withHeader(headerNodes, new RunningElementRenderer());
      }
    }

    if (schema.containsKey('footer')) {
      List<Object> footerNodes = (List<Object>) schema.get('footer');
      if (!footerNodes.isEmpty()) {
        doc.withFooter(footerNodes, new RunningElementRenderer());
      }
    }

    Long pWall2 = System.currentTimeMillis();
    Long pCpu2 = Limits.getCpuTime();

    Integer nodeCount = 0;
    if (schema.containsKey('nodes')) {
      List<Object> nodes = (List<Object>) schema.get('nodes');
      nodeCount = nodes.size();
      processNodesIterative(doc, nodes);
    }

    Long pWall3 = System.currentTimeMillis();
    Long pCpu3 = Limits.getCpuTime();

    System.debug(
      '[PERF] deserialize  wall=' +
        (pWall1 - pWall0) +
        'ms cpu=' +
        (pCpu1 - pCpu0) +
        'ms'
    );
    System.debug(
      '[PERF] docSetup     wall=' +
        (pWall2 - pWall1) +
        'ms cpu=' +
        (pCpu2 - pCpu1) +
        'ms'
    );
    System.debug(
      '[PERF] processNodes wall=' +
        (pWall3 - pWall2) +
        'ms cpu=' +
        (pCpu3 - pCpu2) +
        'ms rootNodes=' +
        nodeCount
    );

    return doc;
  }

  /**
   * Processes nodes iteratively using a stack to avoid recursion and heap issues.
   * Two parallel lists replace a NodeWork wrapper class, eliminating per-node
   * object allocation. The DSL streams HTML directly so we only track traversal state.
   */
  private static void processNodesIterative(
    DocIntentDocument doc,
    List<Object> nodes
  ) {
    List<Map<String, Object>> stackNodes = new List<Map<String, Object>>();
    List<Boolean> stackClosing = new List<Boolean>();

    for (Integer i = nodes.size() - 1; i >= 0; i--) {
      stackNodes.add((Map<String, Object>) nodes[i]);
      stackClosing.add(false);
    }

    while (!stackNodes.isEmpty()) {
      Integer top = stackNodes.size() - 1;
      Map<String, Object> node = stackNodes.remove(top);
      Boolean isClosing = stackClosing.remove(top);
      String nodeType = (String) node.get('type');

      if (isClosing) {
        String closingBuilderType = (String) node.get('builderType');
        if (nodeType == 'section') {
          if (closingBuilderType == 'grid') {
            // grid is a logical grouping only — no DSL close needed
          } else if (closingBuilderType == 'grid-row') {
            doc.endLayout();
          } else if (closingBuilderType == 'grid-column') {
            doc.endFragment();
          } else {
            doc.endSection();
          }
        } else if (nodeType == 'ul') {
          doc.endUl();
        } else if (nodeType == 'ol') {
          doc.endOl();
        } else if (nodeType == 'li') {
          doc.endLi();
        }
        continue;
      }

      if (nodeType == 'section') {
        String builderType = (String) node.get('builderType');
        List<Map<String, Object>> customChildren = null;

        if (builderType == 'grid') {
          List<Object> gridCols = (List<Object>) node.get('children');
          if (gridCols != null) {
            customChildren = buildGridRowNodes(gridCols);
          }
        } else if (builderType == 'grid-row') {
          doc.layout();
        } else if (builderType == 'grid-column') {
          String widthPercent = extractFragmentWidth(node);
          String bgColor = extractColumnBackgroundColor(node);
          if (String.isNotBlank(bgColor)) {
            doc.fragmentWidth(widthPercent, bgColor);
          } else {
            doc.fragmentWidth(widthPercent);
          }
        } else {
          String precomputedCss = (String) node.get('_css');
          if (precomputedCss != null) {
            doc.section(DocIntentStyle.fromCss(precomputedCss));
          } else {
            Map<String, Object> styleData = (Map<String, Object>) node.get(
              'style'
            );
            if (styleData != null) {
              doc.section(parseStyle(styleData));
            } else {
              doc.section();
            }
          }
        }

        stackNodes.add(node);
        stackClosing.add(true);

        if (customChildren != null) {
          for (Integer i = customChildren.size() - 1; i >= 0; i--) {
            stackNodes.add(customChildren[i]);
            stackClosing.add(false);
          }
        } else {
          List<Object> children = (List<Object>) node.get('children');
          if (children != null) {
            for (Integer i = children.size() - 1; i >= 0; i--) {
              stackNodes.add((Map<String, Object>) children[i]);
              stackClosing.add(false);
            }
          }
        }
      } else if (nodeType == 'heading') {
        applyHeading(doc, node);
      } else if (nodeType == 'paragraph') {
        applyParagraph(doc, node);
      } else if (nodeType == 'text') {
        applyText(doc, node);
      } else if (nodeType == 'link') {
        applyLink(doc, node);
      } else if (nodeType == 'list') {
        applyList(doc, node);
      } else if (nodeType == 'ul') {
        doc.ul();
        stackNodes.add(node);
        stackClosing.add(true);
        List<Object> ulChildren = (List<Object>) node.get('children');
        if (ulChildren != null) {
          for (Integer i = ulChildren.size() - 1; i >= 0; i--) {
            stackNodes.add((Map<String, Object>) ulChildren[i]);
            stackClosing.add(false);
          }
        }
      } else if (nodeType == 'ol') {
        doc.ol();
        stackNodes.add(node);
        stackClosing.add(true);
        List<Object> olChildren = (List<Object>) node.get('children');
        if (olChildren != null) {
          for (Integer i = olChildren.size() - 1; i >= 0; i--) {
            stackNodes.add((Map<String, Object>) olChildren[i]);
            stackClosing.add(false);
          }
        }
      } else if (nodeType == 'li') {
        doc.li();
        String liValue = (String) node.get('value');
        if (liValue != null) {
          doc.text(liValue);
        }
        stackNodes.add(node);
        stackClosing.add(true);
        List<Object> liChildren = (List<Object>) node.get('children');
        if (liChildren != null) {
          for (Integer i = liChildren.size() - 1; i >= 0; i--) {
            stackNodes.add((Map<String, Object>) liChildren[i]);
            stackClosing.add(false);
          }
        }
      } else if (nodeType == 'lineBreak') {
        applyLineBreak(doc);
      } else if (nodeType == 'pageBreak') {
        applyPageBreak(doc);
      } else if (nodeType == 'pageNumber') {
        Map<String, Object> pnStyle = (Map<String, Object>) node.get('style');
        doc.pageNumber(pnStyle != null ? parseStyle(pnStyle) : null);
      } else if (nodeType == 'pageCount') {
        Map<String, Object> pcStyle = (Map<String, Object>) node.get('style');
        doc.pageCount(pcStyle != null ? parseStyle(pcStyle) : null);
      } else if (nodeType == 'image') {
        applyImage(doc, node);
      } else if (nodeType == 'table') {
        normalizeTableBorderForPdf(node);
        Map<String, Object> tableStyle = (Map<String, Object>) node.get(
          'style'
        );
        if (tableStyle != null) {
          doc.table(parseStyle(tableStyle));
        } else {
          doc.table();
        }
        List<Object> tableChildren = (List<Object>) node.get('children');
        if (tableChildren != null && !tableChildren.isEmpty()) {
          Map<String, Object> hc = (Map<String, Object>) node.get(
            'headerConfig'
          );
          Boolean showHeader = hc == null || hc.get('showHeader') != false;
          Boolean repeatHeader = hc == null || hc.get('repeatHeader') != false;
          Integer bodyStart = showHeader ? 1 : 0;

          // Push body rows directly (no <tbody> wrapper — Flying Saucer renders
          // tbody as a row-group block that introduces unwanted vertical space).
          for (Integer i = tableChildren.size() - 1; i >= bodyStart; i--) {
            stackNodes.add((Map<String, Object>) tableChildren[i]);
            stackClosing.add(false);
          }
          // Inject column widths into each cell's style so the PDF renderer applies them.
          if (node.containsKey('columns')) {
            List<Object> columns = (List<Object>) node.get('columns');
            for (Object rowObj : tableChildren) {
              Map<String, Object> row = (Map<String, Object>) rowObj;
              if (!row.containsKey('children'))
                continue;
              List<Object> cells = (List<Object>) row.get('children');
              for (
                Integer ci = 0; ci < cells.size() && ci < columns.size(); ci++
              ) {
                Map<String, Object> col = (Map<String, Object>) columns[ci];
                String colWidth = (String) col.get('width');
                if (String.isBlank(colWidth))
                  continue;
                Map<String, Object> cellNode = (Map<String, Object>) cells[ci];
                Map<String, Object> cellStyle = cellNode.containsKey('style')
                  ? new Map<String, Object>(
                      (Map<String, Object>) cellNode.get('style')
                    )
                  : new Map<String, Object>();
                cellStyle.put('width', colWidth);
                cellNode.put('style', cellStyle);
              }
            }
          }

          // Push thead section last so it is processed first (LIFO).
          // repeatHeader:false skips the <thead> wrapper so the header row
          // does not repeat when the table spans multiple pages.
          if (showHeader) {
            if (repeatHeader) {
              stackNodes.add(
                new Map<String, Object>{ 'type' => '_thead_close' }
              );
              stackClosing.add(false);
            }
            stackNodes.add((Map<String, Object>) tableChildren[0]);
            stackClosing.add(false);
            if (repeatHeader) {
              stackNodes.add(
                new Map<String, Object>{ 'type' => '_thead_open' }
              );
              stackClosing.add(false);
            }
          }
        }
      } else if (nodeType == 'row') {
        // allowPageBreak:true overrides the row.base page-break-inside:avoid default
        Boolean allowPageBreak = node.get('allowPageBreak') == true;
        Map<String, Object> rowStyleData = (Map<String, Object>) node.get(
          'style'
        );
        if (rowStyleData != null || allowPageBreak) {
          DocIntentStyle rowStyle = rowStyleData != null
            ? parseStyle(rowStyleData)
            : new DocIntentStyle();
          if (allowPageBreak) {
            rowStyle.set('page-break-inside', 'auto');
          }
          doc.row(rowStyle);
        } else {
          doc.row();
        }
        List<Object> rowChildren = (List<Object>) node.get('children');
        if (rowChildren != null) {
          for (Integer i = rowChildren.size() - 1; i >= 0; i--) {
            stackNodes.add((Map<String, Object>) rowChildren[i]);
            stackClosing.add(false);
          }
        }
      } else if (nodeType == 'cell') {
        applyCell(doc, node);
      } else if (nodeType == '_thead_open') {
        doc.openTableHeader();
      } else if (nodeType == '_thead_close') {
        doc.closeTableHeader();
      }
    }
  }

  /**
   * Apply heading node - DSL generates HTML directly
   */
  private static void applyHeading(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String value = buildInlineLinkContent((String) node.get('value'), node);
    DocIntentHeadingLevel level = parseHeadingLevel((String) node.get('level'));
    String precomputedCss = (String) node.get('_css');
    if (precomputedCss != null) {
      doc.heading(value, level, DocIntentStyle.fromCss(precomputedCss));
    } else {
      Map<String, Object> styleData = (Map<String, Object>) node.get('style');
      if (styleData != null) {
        doc.heading(value, level, parseStyle(styleData));
      } else {
        doc.heading(value, level);
      }
    }
  }

  /**
   * Apply paragraph node - DSL generates HTML directly
   */
  private static void applyParagraph(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String value = buildInlineLinkContent((String) node.get('value'), node);
    String precomputedCss = (String) node.get('_css');
    if (precomputedCss != null) {
      doc.paragraph(value, DocIntentStyle.fromCss(precomputedCss));
    } else {
      Map<String, Object> styleData = (Map<String, Object>) node.get('style');
      if (styleData != null) {
        doc.paragraph(value, parseStyle(styleData));
      } else {
        doc.paragraph(value);
      }
    }
  }

  /**
   * Apply text node - DSL generates HTML directly
   */
  private static void applyText(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String value = buildInlineLinkContent((String) node.get('value'), node);
    String precomputedCss = (String) node.get('_css');
    if (precomputedCss != null) {
      doc.text(value, DocIntentStyle.fromCss(precomputedCss));
    } else {
      Map<String, Object> styleData = (Map<String, Object>) node.get('style');
      if (styleData != null) {
        doc.text(value, parseStyle(styleData));
      } else {
        doc.text(value);
      }
    }
  }

  /**
   * Apply link node - DSL generates <a href="...">text</a> directly
   */
  private static void applyLink(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String text = (String) node.get('value');
    String href = (String) node.get('href');
    Map<String, Object> styleData = (Map<String, Object>) node.get('style');
    if (styleData != null) {
      doc.link(text, href, parseStyle(styleData));
    } else {
      doc.link(text, href);
    }
  }

  /**
   * Apply list node from builder shorthand: {type:"list", listType:"ul|ol", items:[...]}
   */
  private static void applyList(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String listType = normalizeListTypeVariant((String) node.get('listType'));
    String defaultChildListType = node.containsKey('defaultChildListType')
      ? normalizeListTypeVariant((String) node.get('defaultChildListType'))
      : null;
    List<Object> items = node.containsKey('items')
      ? (List<Object>) node.get('items')
      : new List<Object>();

    // Read user-defined styles from the builder (font, color, spacing, border, etc.)
    String precomputedCss = (String) node.get('_css');
    DocIntentStyle listStyle = precomputedCss != null
      ? DocIntentStyle.fromCss(precomputedCss)
      : (node.containsKey('style')
          ? parseStyle((Map<String, Object>) node.get('style'))
          : null);

    applyListItems(doc, listType, items, defaultChildListType, listStyle);
  }

  private static void applyListItems(
    DocIntentDocument doc,
    String listType,
    List<Object> items
  ) {
    applyListItems(doc, listType, items, null, null);
  }

  private static void applyListItems(
    DocIntentDocument doc,
    String listType,
    List<Object> items,
    String defaultChildListType
  ) {
    applyListItems(doc, listType, items, defaultChildListType, null);
  }

  // listStyle is applied only to the outermost ul/ol tag; nested lists inherit nothing.
  private static void applyListItems(
    DocIntentDocument doc,
    String listType,
    List<Object> items,
    String defaultChildListType,
    DocIntentStyle listStyle
  ) {
    String effectiveListType = normalizeListTypeVariant(listType);
    Boolean isOrdered = isOrderedListType(effectiveListType);
    String orderedCssType = resolveOrderedListCssType(effectiveListType);
    Boolean wrapOrderedVariant = isOrdered && String.isNotBlank(orderedCssType);

    if (wrapOrderedVariant) {
      doc.section(new DocIntentStyle().set('list-style-type', orderedCssType));
    }

    if (isOrdered) {
      if (listStyle != null) {
        doc.ol(listStyle);
      } else {
        doc.ol();
      }
    } else {
      if (listStyle != null) {
        doc.ul(listStyle);
      } else {
        doc.ul();
      }
    }

    for (Object itemObj : items) {
      String itemText;
      List<Object> childItems = new List<Object>();

      if (itemObj instanceof Map<String, Object>) {
        Map<String, Object> itemMap = (Map<String, Object>) itemObj;
        itemText = itemMap.containsKey('text')
          ? (String) itemMap.get('text')
          : (String) itemMap.get('value');
        if (itemMap.containsKey('children')) {
          childItems = (List<Object>) itemMap.get('children');
        }
      } else {
        itemText = itemObj == null ? null : String.valueOf(itemObj);
      }

      if (
        String.isBlank(itemText) && (childItems == null || childItems.isEmpty())
      ) {
        continue;
      }

      doc.li();
      if (String.isNotBlank(itemText)) {
        doc.text(itemText);
      }

      if (childItems != null && !childItems.isEmpty()) {
        String itemChildType = itemObj instanceof Map<String, Object> &&
          ((Map<String, Object>) itemObj).containsKey('childListType')
          ? normalizeListTypeVariant(
              (String) ((Map<String, Object>) itemObj).get('childListType')
            )
          : null;

        String nestedListType = String.isNotBlank(itemChildType)
          ? itemChildType
          : (String.isNotBlank(defaultChildListType)
              ? defaultChildListType
              : effectiveListType);

        String nestedDefaultChildType = itemObj instanceof Map<String, Object> &&
          ((Map<String, Object>) itemObj).containsKey('defaultChildListType')
          ? normalizeListTypeVariant(
              (String) ((Map<String, Object>) itemObj)
                .get('defaultChildListType')
            )
          : defaultChildListType;

        applyListItems(doc, nestedListType, childItems, nestedDefaultChildType);
      }

      doc.endLi();
    }

    if (isOrdered) {
      doc.endOl();
    } else {
      doc.endUl();
    }

    if (wrapOrderedVariant) {
      doc.endSection();
    }
  }

  private static String normalizeListTypeVariant(String listType) {
    if (String.isBlank(listType)) {
      return 'ul';
    }

    String normalized = String.valueOf(listType).trim().toLowerCase();

    if (normalized == 'ol') {
      return 'ol-decimal';
    }

    if (normalized.startsWith('ol-')) {
      return normalized;
    }

    return 'ul';
  }

  private static Boolean isOrderedListType(String listType) {
    return String.isNotBlank(listType) && listType.startsWith('ol');
  }

  private static String resolveOrderedListCssType(String listType) {
    if (!isOrderedListType(listType)) {
      return null;
    }

    String normalized = normalizeListTypeVariant(listType);

    if (normalized == 'ol-decimal') {
      return null; // default browser behavior
    }
    if (normalized == 'ol-lower-alpha') {
      return 'lower-alpha';
    }
    if (normalized == 'ol-upper-alpha') {
      return 'upper-alpha';
    }
    if (normalized == 'ol-lower-roman') {
      return 'lower-roman';
    }
    if (normalized == 'ol-upper-roman') {
      return 'upper-roman';
    }

    return null;
  }

  private static Boolean hasInlineLinkPlaceholder(String value) {
    if (String.isBlank(value)) {
      return false;
    }

    Matcher matcher = INLINE_LINK_PLACEHOLDER_PATTERN.matcher(value);
    return matcher.find();
  }

  private static void applyParagraphWithInlineLinks(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String source = (String) node.get('value');
    if (source == null) {
      source = '';
    }

    Map<String, Object> styleData = node.containsKey('style')
      ? (Map<String, Object>) node.get('style')
      : null;
    DocIntentStyle paragraphStyle = styleData == null
      ? new DocIntentStyle()
      : parseStyle(styleData);

    // Preserve paragraph-like spacing when rendering as inline fragments.
    if (
      styleData == null ||
      (!styleData.containsKey('margin') &&
      !styleData.containsKey('margin-bottom') &&
      !styleData.containsKey('spacing'))
    ) {
      paragraphStyle.set('margin-bottom', '8px');
    }

    doc.section(paragraphStyle);

    Map<String, Map<String, String>> linkConfigByKey = buildInlineLinkConfigMap(
      node
    );

    Matcher matcher = INLINE_LINK_PLACEHOLDER_PATTERN.matcher(source);
    Integer cursor = 0;

    while (matcher.find()) {
      Integer start = matcher.start();
      Integer matchEnd = matcher.end();

      if (start > cursor) {
        String plainChunk = source.substring(cursor, start);
        if (!String.isEmpty(plainChunk)) {
          doc.text(plainChunk);
        }
      }

      String rawKey = matcher.group(1);
      String key = rawKey == null ? '' : rawKey.trim();
      Map<String, String> config = linkConfigByKey.get(key);

      String label = key;
      String url = '';

      if (config != null) {
        String cfgLabel = config.get('label');
        String cfgUrl = config.get('url');
        if (String.isNotBlank(cfgLabel)) {
          label = cfgLabel;
        }
        if (String.isNotBlank(cfgUrl)) {
          url = cfgUrl;
        }
      }

      if (String.isBlank(url)) {
        if (!String.isEmpty(label)) {
          doc.text(label);
        }
      } else {
        DocIntentStyle linkStyle = new DocIntentStyle()
          .set('color', '#007bff')
          .set('text-decoration', 'underline');
        doc.link(label, url, linkStyle);
      }

      cursor = matchEnd;
    }

    if (cursor < source.length()) {
      String tail = source.substring(cursor);
      if (!String.isEmpty(tail)) {
        doc.text(tail);
      }
    }

    doc.endSection();
  }

  private static String buildInlineLinkContent(
    String value,
    Map<String, Object> node
  ) {
    String source = value == null ? '' : value;
    if (!source.contains('[')) {
      return source;
    }
    Matcher matcher = INLINE_LINK_PLACEHOLDER_PATTERN.matcher(source);

    if (!matcher.find()) {
      return source;
    }

    matcher.reset();
    Map<String, Map<String, String>> linkConfigByKey = buildInlineLinkConfigMap(
      node
    );

    Integer cursor = 0;
    List<String> chunks = new List<String>();

    while (matcher.find()) {
      Integer start = matcher.start();
      Integer matchEnd = matcher.end();

      if (start > cursor) {
        chunks.add(source.substring(cursor, start));
      }

      String rawKey = matcher.group(1);
      String key = rawKey == null ? '' : rawKey.trim();
      Map<String, String> config = linkConfigByKey.get(key);

      String label = key;
      String url = '';

      if (config != null) {
        String cfgLabel = config.get('label');
        String cfgUrl = config.get('url');
        if (String.isNotBlank(cfgLabel)) {
          label = cfgLabel;
        }
        if (String.isNotBlank(cfgUrl)) {
          url = cfgUrl;
        }
      }

      if (String.isBlank(url)) {
        chunks.add(label);
      } else {
        chunks.add(
          '<a href="' +
            url +
            '" target="_blank" style="color:#007bff; text-decoration:underline;">' +
            label +
            '</a>'
        );
      }

      cursor = matchEnd;
    }

    if (cursor < source.length()) {
      chunks.add(source.substring(cursor));
    }

    return String.join(chunks, '');
  }

  private static void applyTextWithInlineLinks(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String source = (String) node.get('value');
    if (source == null) {
      source = '';
    }

    Map<String, Object> styleData = node.containsKey('style')
      ? (Map<String, Object>) node.get('style')
      : null;
    DocIntentStyle baseStyle = styleData == null ? null : parseStyle(styleData);

    DocIntentStyle linkOverride = new DocIntentStyle()
      .set('color', '#007bff')
      .set('text-decoration', 'underline');
    DocIntentStyle linkStyle = baseStyle == null
      ? linkOverride
      : baseStyle.mergeWith(linkOverride);

    Map<String, Map<String, String>> linkConfigByKey = buildInlineLinkConfigMap(
      node
    );

    Matcher matcher = INLINE_LINK_PLACEHOLDER_PATTERN.matcher(source);
    Integer cursor = 0;

    while (matcher.find()) {
      Integer start = matcher.start();
      Integer matchEnd = matcher.end();

      if (start > cursor) {
        String plainChunk = source.substring(cursor, start);
        if (!String.isEmpty(plainChunk)) {
          if (baseStyle != null) {
            doc.text(plainChunk, baseStyle);
          } else {
            doc.text(plainChunk);
          }
        }
      }

      String rawKey = matcher.group(1);
      String key = rawKey == null ? '' : rawKey.trim();
      Map<String, String> config = linkConfigByKey.get(key);

      String label = key;
      String url = '';

      if (config != null) {
        String cfgLabel = config.get('label');
        String cfgUrl = config.get('url');
        if (String.isNotBlank(cfgLabel)) {
          label = cfgLabel;
        }
        if (String.isNotBlank(cfgUrl)) {
          url = cfgUrl;
        }
      }

      if (String.isBlank(url)) {
        if (!String.isEmpty(label)) {
          if (baseStyle != null) {
            doc.text(label, baseStyle);
          } else {
            doc.text(label);
          }
        }
      } else {
        doc.link(label, url, linkStyle);
      }

      cursor = matchEnd;
    }

    if (cursor < source.length()) {
      String tail = source.substring(cursor);
      if (!String.isEmpty(tail)) {
        if (baseStyle != null) {
          doc.text(tail, baseStyle);
        } else {
          doc.text(tail);
        }
      }
    }
  }

  private static Map<String, Map<String, String>> buildInlineLinkConfigMap(
    Map<String, Object> node
  ) {
    Map<String, Map<String, String>> byKey = new Map<String, Map<String, String>>();
    if (node == null || !node.containsKey('inlineLinks')) {
      return byKey;
    }

    List<Object> configs = (List<Object>) node.get('inlineLinks');
    if (configs == null) {
      return byKey;
    }

    for (Object cfgObj : configs) {
      if (!(cfgObj instanceof Map<String, Object>)) {
        System.debug(
          LoggingLevel.WARN,
          'DocIntentJsonParser: Skipping malformed inlineLinks entry (not a Map)'
        );
        continue;
      }

      Map<String, Object> cfg = (Map<String, Object>) cfgObj;
      String key = cfg.containsKey('key') ? (String) cfg.get('key') : null;
      if (String.isBlank(key)) {
        System.debug(
          LoggingLevel.WARN,
          'DocIntentJsonParser: Skipping inlineLinks entry with blank or missing key'
        );
        continue;
      }

      byKey.put(
        key.trim(),
        new Map<String, String>{
          'label' => cfg.containsKey('label')
            ? (String) cfg.get('label')
            : null,
          'url' => cfg.containsKey('url') ? (String) cfg.get('url') : null
        }
      );
    }

    return byKey;
  }

  /**
   * Apply line break primitive - DSL generates <br /> directly
   */
  private static void applyLineBreak(DocIntentDocument doc) {
    doc.lineBreak();
  }

  /**
   * Apply page break primitive - DSL generates a page break directly
   */
  private static void applyPageBreak(DocIntentDocument doc) {
    doc.pageBreak();
  }

  /**
   * Apply image node - DSL generates HTML directly.
   *
   * Salesforce's Blob.toPdf() PDF engine cannot render images from base64 data: URIs.
   * When the src is a data: URI, the image blob is uploaded as a ContentVersion so
   * the PDF engine can fetch it via an internal Salesforce URL.
   */
  private static void applyImage(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String src = (String) node.get('value');
    String alt = (String) node.get('alt');
    if (alt == null) {
      alt = '';
    }

    // Convert base64 data URI → ContentVersion → download URL
    if (String.isNotBlank(src) && src.startsWith('data:')) {
      src = resolveDataUriToContentUrl(src);
      // If conversion failed, skip rendering this image to avoid a blank-src exception.
      if (String.isBlank(src)) {
        return;
      }
    }

    Map<String, Object> styleData = (Map<String, Object>) node.get('style');
    doc.image(src, alt, styleData != null ? parseStyle(styleData) : null);
  }

  /**
   * Converts a base64 data URI (data:{mime};base64,{data}) into a temporary
   * Salesforce ContentVersion and returns the internal download URL, which
   * Salesforce's PDF rendering engine can resolve.
   *
   * Returns null on any parse or DML failure (caller passes null src → PDF
   * engine renders a missing-image placeholder rather than crashing).
   */
  private static String resolveDataUriToContentUrl(String dataUri) {
    try {
      // Expected format: data:{mimeType};base64,{base64Data}
      Integer commaIndex = dataUri.indexOf(',');
      if (commaIndex == -1) {
        return null;
      }

      String header = dataUri.substring(5, commaIndex); // strip leading "data:"
      String base64Data = dataUri.substring(commaIndex + 1);

      // Parse mime type (e.g. "image/jpeg;base64" → "image/jpeg")
      String mimeType = 'image/png';
      if (header.contains(';')) {
        mimeType = header.substring(0, header.indexOf(';'));
      } else {
        mimeType = header;
      }

      // Derive a safe file extension
      String subType = mimeType.substringAfter('/').toLowerCase();
      if (subType == 'jpeg') {
        subType = 'jpg';
      }
      if (String.isBlank(subType) || subType.length() > 10) {
        subType = 'png';
      }

      Blob imageBlob = EncodingUtil.base64Decode(base64Data);

      ContentVersion cv = new ContentVersion();
      cv.Title = 'DocIntentImg_' + Datetime.now().getTime();
      cv.PathOnClient = 'image.' + subType;
      cv.VersionData = imageBlob;
      cv.IsMajorVersion = false;
      insert as user cv;

      // Build the internal Salesforce download URL.
      // Salesforce's PDF renderer runs within the same org infrastructure
      // and can resolve shepherd download URLs with the active session.
      // URL.getSalesforceBaseUrl() was removed in v58; use URL.getOrgDomainUrl().
      String baseUrl = URL.getOrgDomainUrl().toExternalForm();
      return baseUrl + '/sfc/servlet.shepherd/version/download/' + cv.Id;
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'DocIntentJsonParser: Failed to resolve data URI to ContentVersion: ' +
        e.getMessage()
      );
      return null;
    }
  }

  /**
   * Apply cell node - DSL generates HTML directly
   */
  private static void applyCell(
    DocIntentDocument doc,
    Map<String, Object> node
  ) {
    String value = (String) node.get('value');
    String precomputedCss = (String) node.get('_css');
    if (precomputedCss != null) {
      doc.cell(value, DocIntentStyle.fromCss(precomputedCss));
    } else {
      Map<String, Object> styleData = (Map<String, Object>) node.get('style');
      if (styleData != null) {
        doc.cell(value, parseStyle(styleData));
      } else {
        doc.cell(value);
      }
    }
  }

  private static List<Map<String, Object>> buildGridRowNodes(
    List<Object> columns
  ) {
    List<Map<String, Object>> rows = new List<Map<String, Object>>();
    if (columns == null || columns.isEmpty()) {
      return rows;
    }

    Decimal fallbackWeight = resolveGridFallbackWeight(columns);
    Integer rowIndex = 0;
    List<Map<String, Object>> currentRowColumns = new List<Map<String, Object>>();
    Decimal currentRowWeight = 0;

    for (Object columnObj : columns) {
      Map<String, Object> originalCol = (Map<String, Object>) columnObj;
      Map<String, Object> colNode = cloneNodeMap(originalCol);
      Decimal colWeight = extractGridWidthWeight(colNode);
      if (colWeight == null || colWeight <= 0) {
        colWeight = fallbackWeight;
      }
      if (colWeight > GRID_ROW_TOTAL_WIDTH) {
        colWeight = GRID_ROW_TOTAL_WIDTH;
      }

      if (
        !currentRowColumns.isEmpty() &&
        (currentRowColumns.size() >= GRID_COLUMNS_PER_ROW ||
        currentRowWeight + colWeight >
        GRID_ROW_TOTAL_WIDTH + GRID_ROW_WIDTH_EPSILON)
      ) {
        rows.add(buildGridRowNode(currentRowColumns, rowIndex));
        rowIndex++;
        currentRowColumns = new List<Map<String, Object>>();
        currentRowWeight = 0;
      }

      colNode.put('__gridWeight', colWeight);
      currentRowColumns.add(colNode);
      currentRowWeight += colWeight;
    }

    if (!currentRowColumns.isEmpty()) {
      rows.add(buildGridRowNode(currentRowColumns, rowIndex));
    }

    return rows;
  }

  private static Decimal resolveGridFallbackWeight(List<Object> columns) {
    Decimal totalWeight = 0;
    Integer weightedColumns = 0;

    for (Object columnObj : columns) {
      Decimal colWeight = extractGridWidthWeight(
        (Map<String, Object>) columnObj
      );
      if (colWeight != null && colWeight > 0) {
        totalWeight += colWeight;
        weightedColumns++;
      }
    }

    if (weightedColumns > 0) {
      return totalWeight / weightedColumns;
    }

    Decimal columnCount = Decimal.valueOf(
      Math.max(1, Math.min(columns.size(), GRID_COLUMNS_PER_ROW))
    );
    return GRID_ROW_TOTAL_WIDTH / columnCount;
  }

  private static Map<String, Object> buildGridRowNode(
    List<Map<String, Object>> rowColumns,
    Integer rowIndex
  ) {
    Decimal rowWeight = 0;

    for (Map<String, Object> colNode : rowColumns) {
      Decimal colWeight = (Decimal) colNode.get('__gridWeight');
      if (colWeight == null || colWeight <= 0) {
        colWeight = 1;
        colNode.put('__gridWeight', colWeight);
      }
      rowWeight += colWeight;
    }

    Decimal scaleFactor = 1;
    if (rowWeight > GRID_ROW_TOTAL_WIDTH && rowWeight > 0) {
      scaleFactor = GRID_ROW_TOTAL_WIDTH / rowWeight;
    }

    for (Map<String, Object> colNode : rowColumns) {
      Decimal colWeight = (Decimal) colNode.get('__gridWeight');
      colNode.remove('__gridWeight');

      Decimal normalizedWidth = colWeight * scaleFactor;
      Map<String, Object> style = colNode.containsKey('style')
        ? (Map<String, Object>) colNode.get('style')
        : new Map<String, Object>();
      Map<String, Object> nextStyle = new Map<String, Object>();
      nextStyle.putAll(style);
      nextStyle.put('width', formatPercent(normalizedWidth));
      colNode.put('style', nextStyle);
    }

    Map<String, Object> rowNode = new Map<String, Object>();
    rowNode.put('type', 'section');
    rowNode.put('builderType', 'grid-row');
    List<Object> rowChildren = new List<Object>();
    for (Map<String, Object> rowColumn : rowColumns) {
      rowChildren.add(rowColumn);
    }
    rowNode.put('children', rowChildren);
    rowNode.put('id', 'grid_row_' + rowIndex);

    return rowNode;
  }

  private static Map<String, Object> cloneNodeMap(Map<String, Object> node) {
    Map<String, Object> cloned = new Map<String, Object>();
    for (String key : node.keySet()) {
      Object value = node.get(key);
      if (key == 'style' && value != null) {
        Map<String, Object> styleMap = (Map<String, Object>) value;
        Map<String, Object> styleClone = new Map<String, Object>();
        styleClone.putAll(styleMap);
        cloned.put(key, styleClone);
      } else {
        cloned.put(key, value);
      }
    }
    return cloned;
  }

  private static Decimal extractGridWidthWeight(
    Map<String, Object> columnNode
  ) {
    if (!columnNode.containsKey('style')) {
      return null;
    }

    Map<String, Object> style = (Map<String, Object>) columnNode.get('style');
    if (style == null || !style.containsKey('width')) {
      return null;
    }

    String raw = String.valueOf(style.get('width'));
    if (String.isBlank(raw)) {
      return null;
    }

    String normalized = raw.replace('%', '').trim();
    try {
      Decimal parsed = Decimal.valueOf(normalized);
      return parsed > 0 ? parsed : null;
    } catch (Exception e) {
      System.debug(
        LoggingLevel.WARN,
        'DocIntentJsonParser: Failed to parse grid width "' +
          raw +
          '": ' +
          e.getMessage()
      );
      return null;
    }
  }

  /**
   * Extract width percentage from a grid-column node for fragmentWidth() call.
   * Returns the width string (e.g., "50%") or "100%" as fallback.
   */
  private static String extractFragmentWidth(Map<String, Object> columnNode) {
    if (!columnNode.containsKey('style')) {
      return '100%';
    }

    Map<String, Object> style = (Map<String, Object>) columnNode.get('style');
    if (style == null || !style.containsKey('width')) {
      return '100%';
    }

    String raw = String.valueOf(style.get('width'));
    if (String.isBlank(raw)) {
      return '100%';
    }

    // Ensure it ends with % and is valid
    String normalized = raw.trim();
    if (!normalized.endsWith('%')) {
      normalized = normalized + '%';
    }

    if (!DocIntentLayoutScale.isValidPercent(normalized)) {
      return '100%';
    }

    return normalized;
  }

  private static String extractColumnBackgroundColor(
    Map<String, Object> columnNode
  ) {
    if (!columnNode.containsKey('style')) {
      return null;
    }
    Map<String, Object> style = (Map<String, Object>) columnNode.get('style');
    if (style == null) {
      return null;
    }
    Object bgVal = style.get('background-color');
    if (bgVal == null) {
      return null;
    }
    String bg = String.valueOf(bgVal).trim();
    return String.isBlank(bg) ? null : bg;
  }

  private static String formatPercent(Decimal value) {
    Decimal rounded = value.setScale(3);
    String text = String.valueOf(rounded);

    if (text.endsWith('.000')) {
      text = text.substring(0, text.length() - 4);
    } else if (text.endsWith('00')) {
      text = text.substring(0, text.length() - 2);
    } else if (text.endsWith('0')) {
      text = text.substring(0, text.length() - 1);
    }

    return text + '%';
  }

  /**
   * Parses style object from JSON
   */
  private static DocIntentStyle parseStyle(Map<String, Object> styleData) {
    DocIntentStyle style = new DocIntentStyle();

    for (String key : styleData.keySet()) {
      if (STYLE_BUILDER_ONLY_KEYS.contains(key)) {
        continue;
      }
      Object value = styleData.get(key);

      if (key == 'spacing') {
        style.spacing(parseSpacing((Map<String, Object>) value));
      } else if (key == 'bold' && (Boolean) value == true) {
        style.bold();
      } else if (key == 'italic' && (Boolean) value == true) {
        style.italic();
      } else if (key == 'underline' && (Boolean) value == true) {
        style.underline();
      } else if (key == 'strike' && (Boolean) value == true) {
        style.strike();
      } else {
        style.set(key, String.valueOf(value));
      }
    }

    return style;
  }

  /**
   * Blob.toPdf has inconsistent support for table-level border rendering.
   * To preserve builder intent, copy table border to cells so grid lines render.
   */
  private static void normalizeTableBorderForPdf(
    Map<String, Object> tableNode
  ) {
    if (tableNode == null) {
      return;
    }

    if (!tableNode.containsKey('children')) {
      return;
    }

    List<Object> rows = (List<Object>) tableNode.get('children');
    if (rows == null || rows.isEmpty()) {
      return;
    }

    Map<String, Object> headerConfig = tableNode.containsKey('headerConfig')
      ? (Map<String, Object>) tableNode.get('headerConfig')
      : null;
    Boolean showHeader =
      headerConfig == null ||
      headerConfig.get('showHeader') != false;

    for (Integer r = 0; r < rows.size(); r++) {
      // Skip header row in normalization when it will not be rendered.
      if (r == 0 && !showHeader) {
        continue;
      }

      Map<String, Object> row = (Map<String, Object>) rows[r];
      if (row == null || !row.containsKey('children')) {
        continue;
      }

      List<Object> cells = (List<Object>) row.get('children');
      if (cells == null || cells.isEmpty()) {
        continue;
      }

      for (Integer c = 0; c < cells.size(); c++) {
        Map<String, Object> cell = (Map<String, Object>) cells[c];
        if (cell == null) {
          continue;
        }

        Map<String, Object> cellStyle = cell.containsKey('style')
          ? (Map<String, Object>) cell.get('style')
          : new Map<String, Object>();

        // First row is the header — apply headerConfig styles as defaults.
        if (r == 0) {
          String hcFontWeight = headerConfig != null &&
            headerConfig.containsKey('fontWeight')
            ? (String) headerConfig.get('fontWeight')
            : 'bold';
          String hcBgColor = headerConfig != null &&
            headerConfig.containsKey('bgColor')
            ? (String) headerConfig.get('bgColor')
            : '';
          String hcHAlign = headerConfig != null &&
            headerConfig.containsKey('hAlign')
            ? (String) headerConfig.get('hAlign')
            : '';
          String hcVAlign = headerConfig != null &&
            headerConfig.containsKey('vAlign')
            ? (String) headerConfig.get('vAlign')
            : '';

          if (
            !cellStyle.containsKey('font-weight') &&
            String.isNotBlank(hcFontWeight)
          ) {
            cellStyle.put('font-weight', hcFontWeight);
          }
          if (!cellStyle.containsKey('background-color')) {
            cellStyle.put(
              'background-color',
              String.isNotBlank(hcBgColor) ? hcBgColor : '#f3f4f6'
            );
          }
          if (
            !cellStyle.containsKey('text-align') && String.isNotBlank(hcHAlign)
          ) {
            cellStyle.put('text-align', hcHAlign);
          }
          if (
            !cellStyle.containsKey('vertical-align') &&
            String.isNotBlank(hcVAlign)
          ) {
            cellStyle.put('vertical-align', hcVAlign);
          }
        }

        if (!cell.containsKey('style')) {
          cell.put('style', cellStyle);
        }
      }
    }
  }

  /**
   * Parses spacing object from JSON
   */
  private static DocIntentSpacing parseSpacing(
    Map<String, Object> spacingData
  ) {
    DocIntentSpacing spacing = new DocIntentSpacing();

    for (String key : spacingData.keySet()) {
      String value = String.valueOf(spacingData.get(key));

      if (key == 'margin') {
        spacing.margin(value);
      } else if (key == 'marginTop') {
        spacing.marginTop(value);
      } else if (key == 'marginRight') {
        spacing.marginRight(value);
      } else if (key == 'marginBottom') {
        spacing.marginBottom(value);
      } else if (key == 'marginLeft') {
        spacing.marginLeft(value);
      } else if (key == 'padding') {
        spacing.padding(value);
      } else if (key == 'paddingTop') {
        spacing.paddingTop(value);
      } else if (key == 'paddingRight') {
        spacing.paddingRight(value);
      } else if (key == 'paddingBottom') {
        spacing.paddingBottom(value);
      } else if (key == 'paddingLeft') {
        spacing.paddingLeft(value);
      }
    }

    return spacing;
  }

  /**
   * Parses heading level from string
   */
  private static DocIntentHeadingLevel parseHeadingLevel(String level) {
    if (level == 'H1')
      return DocIntentHeadingLevel.H1;
    if (level == 'H2')
      return DocIntentHeadingLevel.H2;
    if (level == 'H3')
      return DocIntentHeadingLevel.H3;
    if (level == 'H4')
      return DocIntentHeadingLevel.H4;
    if (level == 'H5')
      return DocIntentHeadingLevel.H5;
    if (level == 'H6')
      return DocIntentHeadingLevel.H6;
    return DocIntentHeadingLevel.H1; // default
  }

  /**
   * Builds a DocIntentPageSetup from a JSON map.
   *
   * Supported JSON keys:
   *   size         — "letter" | "a4" | "legal" (default: "letter")
   *   margin       — single CSS length applied to all four sides
   *   marginTop    — CSS length for top margin
   *   marginRight  — CSS length for right margin
   *   marginBottom — CSS length for bottom margin
   *   marginLeft   — CSS length for left margin
   */
  private static DocIntentPageSetup parsePageSetup(Map<String, Object> data) {
    DocIntentPageSetup setup;
    String sizeKey = data.containsKey('size')
      ? (String) data.get('size')
      : null;

    if (sizeKey == 'a4') {
      setup = DocIntentPageSetup.a4();
    } else if (sizeKey == 'legal') {
      setup = DocIntentPageSetup.legal();
    } else {
      setup = DocIntentPageSetup.letter();
    }

    // Custom dimensions override the preset's default size
    if (data.containsKey('customWidth') && data.containsKey('customHeight')) {
      String cw = (String) data.get('customWidth');
      String ch = (String) data.get('customHeight');
      if (String.isNotBlank(cw) && String.isNotBlank(ch)) {
        setup.size(cw, ch);
      }
    }

    // Single margin shorthand takes precedence over individual values
    if (data.containsKey('margin')) {
      setup.margin((String) data.get('margin'));
    } else {
      String top = data.containsKey('marginTop')
        ? (String) data.get('marginTop')
        : null;
      String right = data.containsKey('marginRight')
        ? (String) data.get('marginRight')
        : null;
      String bottom = data.containsKey('marginBottom')
        ? (String) data.get('marginBottom')
        : null;
      String left = data.containsKey('marginLeft')
        ? (String) data.get('marginLeft')
        : null;
      if (top != null || right != null || bottom != null || left != null) {
        setup.margin(
          top != null ? top : '1in',
          right != null ? right : '1in',
          bottom != null ? bottom : '1in',
          left != null ? left : '1in'
        );
      }
    }

    // Apply page numbering if provided
    if (data.containsKey('pageNumbering')) {
      Map<String, Object> pn = (Map<String, Object>) data.get('pageNumbering');
      // pn can be null if the JSON key exists with a null value
      if (pn != null) {
        Boolean enabled =
          pn.containsKey('enabled') && pn.get('enabled') == true;
        if (enabled) {
          String position = pn.containsKey('position')
            ? (String) pn.get('position')
            : 'footer-center';
          String format = pn.containsKey('format')
            ? (String) pn.get('format')
            : 'page-x-of-y';
          // JSON deserializer returns Decimal for numbers; convert via String to be safe
          Integer startFrom = pn.containsKey('startFrom') &&
            pn.get('startFrom') != null
            ? Integer.valueOf(String.valueOf(pn.get('startFrom')))
            : 1;
          setup.pageNumbering(true, position, format, startFrom);
        }
      }
    }

    // Apply orientation after size so that landscape() can swap dimensions.
    // portrait() is a no-op when orientation is already null/portrait (the default),
    // but the Apex model throws if called redundantly — so only call landscape().
    if (data.containsKey('orientation')) {
      String orient = ((String) data.get('orientation')).toLowerCase().trim();
      if (orient == 'landscape') {
        setup.landscape();
      }
      // 'portrait' is the default — no call needed.
    }

    return setup;
  }

  /**
   * Implements DocIntentNodeRenderer so DocIntentDocument can render header/
   * footer node lists to HTML at build time rather than at parse time.
   * Delegates to buildRunningHtml() which lives in this class.
   */
  private class RunningElementRenderer implements DocIntentNodeRenderer {
    public String renderNodesToHtml(List<Object> nodes) {
      return buildRunningHtml(nodes);
    }
  }

  /**
   * Renders a list of JSON nodes to a raw HTML body string for use as a
   * running element (header or footer).
   *
   * Creates a temporary DocIntentDocument, processes the nodes through it,
   * then extracts only the inner body content (strips the outer HTML/head/body
   * wrapper so it can be safely embedded in the parent document's running div).
   *
   * Nodes that are not already wrapped in a section are auto-wrapped so that
   * leaf primitives (paragraph, text, pageNumber, etc.) are valid in context.
   */
  private static String buildRunningHtml(List<Object> nodes) {
    DocIntentDocument miniDoc = DocIntentDocument.create();

    // Determine whether the first node is already a section-level container.
    // If not, auto-wrap all nodes in a section so leaf nodes are valid.
    Boolean needsSectionWrapper =
      nodes.isEmpty() ||
      !isContainerNode((String) ((Map<String, Object>) nodes[0]).get('type'));

    if (needsSectionWrapper) {
      miniDoc.section();
    }

    processNodesIterative(miniDoc, nodes);

    if (needsSectionWrapper) {
      miniDoc.endSection();
    }

    String fullHtml = miniDoc.toHtml();

    // Extract the content between <body...> and </body>
    Integer bodyTagStart = fullHtml.indexOf('<body');
    if (bodyTagStart == -1) {
      return fullHtml;
    }
    Integer bodyContentStart = fullHtml.indexOf('>', bodyTagStart);
    if (bodyContentStart == -1) {
      return fullHtml;
    }
    bodyContentStart++;

    Integer bodyEnd = fullHtml.lastIndexOf('</body>');
    if (bodyEnd <= bodyContentStart) {
      return '';
    }

    return fullHtml.substring(bodyContentStart, bodyEnd);
  }

  /** Returns true for node types that are valid at the document root level. */
  private static Boolean isContainerNode(String nodeType) {
    return nodeType == 'section' ||
      nodeType == 'table' ||
      nodeType == 'ul' ||
      nodeType == 'ol' ||
      nodeType == 'list';
  }

  /**
   * Inner class to implement DocIntentBaseStyles from JSON
   */
  private class JsonBaseStyles implements DocIntentBaseStyles {
    private Map<String, Object> stylesData;

    public JsonBaseStyles(Map<String, Object> data) {
      this.stylesData = data;
    }

    public Map<String, DocIntentStyle> styles() {
      Map<String, DocIntentStyle> result = new Map<String, DocIntentStyle>();

      for (String key : stylesData.keySet()) {
        Map<String, Object> styleData = (Map<String, Object>) stylesData.get(
          key
        );
        result.put(key, parseStyle(styleData));
      }

      return result;
    }
  }
}