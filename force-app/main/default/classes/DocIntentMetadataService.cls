/**
 * Provides object and field metadata for data source configuration
 * Enables declarative field selection without raw SOQL
 */
public with sharing class DocIntentMetadataService {
  /**
   * Get available objects for primary source selection
   */
  @AuraEnabled(cacheable=true)
  public static List<ObjectOption> getAvailableObjects() {
    List<ObjectOption> options = new List<ObjectOption>();

    // Get all objects accessible to user
    Map<String, Schema.SObjectType> globalDescribe = Schema.getGlobalDescribe();

    for (String objectName : globalDescribe.keySet()) {
      Schema.SObjectType objectType = globalDescribe.get(objectName);
      Schema.DescribeSObjectResult describe = objectType.getDescribe();

      // Filter to user-accessible, createable objects
      if (
        describe.isAccessible() &&
        describe.isQueryable() &&
        !describe.isCustomSetting()
      ) {
        options.add(
          new ObjectOption(
            describe.getName(),
            describe.getLabel(),
            describe.getLabelPlural(),
            describe.isCustom()
          )
        );
      }
    }

    // Sort by label
    options.sort();

    return options;
  }

  /**
   * Get fields for a specific object.
   * Includes direct fields AND one-level-deep parent reference fields
   * (e.g. Product2.Name for QuoteLineItem) so cross-object merge tokens
   * can be selected from the field picker without manual entry.
   */
  @AuraEnabled(cacheable=true)
  public static List<FieldOption> getObjectFields(String objectApiName) {
    List<FieldOption> options = new List<FieldOption>();

    try {
      Schema.SObjectType objectType = Schema.getGlobalDescribe()
        .get(objectApiName);
      if (objectType == null) {
        return options;
      }

      Schema.DescribeSObjectResult objDescribe = objectType.getDescribe();
      Map<String, Schema.SObjectField> fieldMap = objDescribe.fields.getMap();

      for (String fieldName : fieldMap.keySet()) {
        Schema.DescribeFieldResult fieldDescribe = fieldMap.get(fieldName)
          .getDescribe();

        if (!fieldDescribe.isAccessible()) {
          continue;
        }

        // Add the direct field
        options.add(
          new FieldOption(
            fieldDescribe.getName(),
            fieldDescribe.getLabel(),
            String.valueOf(fieldDescribe.getType()),
            fieldDescribe.isCustom(),
            fieldDescribe.getReferenceTo().size() > 0
          )
        );

        // For Reference/Lookup fields, also expose one-level-deep fields
        // on the referenced object (e.g. Product2.Name, Product2.ProductCode).
        // This lets users pick cross-object paths like {{QuoteLineItems.Product2.Name}}.
        if (
          fieldDescribe.getType() == Schema.DisplayType.Reference &&
          !fieldDescribe.getReferenceTo().isEmpty() &&
          fieldDescribe.getRelationshipName() != null
        ) {
          String relName = fieldDescribe.getRelationshipName();
          Schema.SObjectType refType = fieldDescribe.getReferenceTo()[0];
          Schema.DescribeSObjectResult refDescribe = refType.getDescribe();
          if (!refDescribe.isAccessible()) {
            continue;
          }

          Map<String, Schema.SObjectField> refFieldMap = refDescribe.fields.getMap();
          for (String refFieldName : refFieldMap.keySet()) {
            Schema.DescribeFieldResult refField = refFieldMap.get(refFieldName)
              .getDescribe();

            // Only accessible, non-reference scalar fields one level deep
            if (
              !refField.isAccessible() ||
              refField.getType() == Schema.DisplayType.Reference
            ) {
              continue;
            }

            options.add(
              new FieldOption(
                relName + '.' + refField.getName(),
                refDescribe.getLabel() +
                  ': ' +
                  refField.getLabel() +
                  ' (' +
                  relName +
                  '.' +
                  refField.getName() +
                  ')',
                String.valueOf(refField.getType()),
                refField.isCustom(),
                false
              )
            );
          }
        }
      }

      // Sort by label
      options.sort();
    } catch (Exception e) {
      System.debug('Error getting fields: ' + e.getMessage());
    }

    return options;
  }

  /**
   * Get child relationships for an object
   */
  @AuraEnabled(cacheable=true)
  public static List<RelationshipOption> getChildRelationships(
    String objectApiName
  ) {
    List<RelationshipOption> options = new List<RelationshipOption>();

    try {
      Schema.SObjectType objectType = Schema.getGlobalDescribe()
        .get(objectApiName);
      if (objectType == null) {
        return options;
      }

      Schema.DescribeSObjectResult objDescribe = objectType.getDescribe();
      List<Schema.ChildRelationship> childRelationships = objDescribe.getChildRelationships();

      for (Schema.ChildRelationship rel : childRelationships) {
        if (
          rel.getRelationshipName() != null &&
          rel.getChildSObject().getDescribe().isAccessible()
        ) {
          options.add(
            new RelationshipOption(
              rel.getRelationshipName(),
              rel.getChildSObject().getDescribe().getLabel() +
                ' (' +
                rel.getRelationshipName() +
                ')',
              rel.getChildSObject().getDescribe().getName(),
              rel.getField().getDescribe().getName()
            )
          );
        }
      }

      // Sort by label
      options.sort();
    } catch (Exception e) {
      System.debug('Error getting relationships: ' + e.getMessage());
    }

    return options;
  }

  /**
   * Object option wrapper
   */
  public class ObjectOption implements Comparable {
    @AuraEnabled
    public String apiName { get; set; }
    @AuraEnabled
    public String label { get; set; }
    @AuraEnabled
    public String pluralLabel { get; set; }
    @AuraEnabled
    public Boolean isCustom { get; set; }

    public ObjectOption(String apiName, String label, Boolean isCustom) {
      this.apiName = apiName;
      this.label = label;
      this.pluralLabel = label;
      this.isCustom = isCustom;
    }

    public ObjectOption(
      String apiName,
      String label,
      String pluralLabel,
      Boolean isCustom
    ) {
      this.apiName = apiName;
      this.label = label;
      this.pluralLabel = pluralLabel;
      this.isCustom = isCustom;
    }

    public Integer compareTo(Object other) {
      ObjectOption otherOption = (ObjectOption) other;
      return this.label.compareTo(otherOption.label);
    }
  }

  /**
   * Field option wrapper
   */
  public class FieldOption implements Comparable {
    @AuraEnabled
    public String apiName { get; set; }
    @AuraEnabled
    public String label { get; set; }
    @AuraEnabled
    public String type { get; set; }
    @AuraEnabled
    public Boolean isCustom { get; set; }
    @AuraEnabled
    public Boolean isReference { get; set; }

    public FieldOption(
      String apiName,
      String label,
      String type,
      Boolean isCustom,
      Boolean isReference
    ) {
      this.apiName = apiName;
      this.label = label;
      this.type = type;
      this.isCustom = isCustom;
      this.isReference = isReference;
    }

    public Integer compareTo(Object other) {
      FieldOption otherOption = (FieldOption) other;
      return this.label.compareTo(otherOption.label);
    }
  }

  /**
   * Relationship option wrapper
   */
  public class RelationshipOption implements Comparable {
    @AuraEnabled
    public String relationshipName { get; set; }
    @AuraEnabled
    public String label { get; set; }
    @AuraEnabled
    public String childObject { get; set; }
    @AuraEnabled
    public String field { get; set; }

    public RelationshipOption(
      String relationshipName,
      String label,
      String childObject,
      String field
    ) {
      this.relationshipName = relationshipName;
      this.label = label;
      this.childObject = childObject;
      this.field = field;
    }

    public Integer compareTo(Object other) {
      RelationshipOption otherOption = (RelationshipOption) other;
      return this.label.compareTo(otherOption.label);
    }
  }

  /**
   * Get parent (lookup/master-detail) objects for a given object.
   * Returns details about objects that this object has a lookup/MD relationship TO.
   */
  @AuraEnabled(cacheable=true)
  public static List<RelationshipOption> getParentRelationships(
    String objectApiName
  ) {
    List<RelationshipOption> options = new List<RelationshipOption>();

    try {
      Schema.SObjectType objectType = Schema.getGlobalDescribe()
        .get(objectApiName);
      if (objectType == null) {
        return options;
      }

      Schema.DescribeSObjectResult objDescribe = objectType.getDescribe();
      Map<String, Schema.SObjectField> fieldMap = objDescribe.fields.getMap();

      Set<String> seen = new Set<String>();
      for (String fieldName : fieldMap.keySet()) {
        Schema.DescribeFieldResult fieldDescribe = fieldMap.get(fieldName)
          .getDescribe();

        if (
          fieldDescribe.isAccessible() &&
          fieldDescribe.getType() == Schema.DisplayType.Reference &&
          !fieldDescribe.getReferenceTo().isEmpty() &&
          fieldDescribe.getRelationshipName() != null
        ) {
          String relName = fieldDescribe.getRelationshipName();
          if (seen.contains(relName)) {
            continue;
          }
          seen.add(relName);

          Schema.SObjectType refType = fieldDescribe.getReferenceTo()[0];
          Schema.DescribeSObjectResult refDescribe = refType.getDescribe();
          String refApiName = refDescribe.getName();

          options.add(
            new RelationshipOption(
              relName,
              refDescribe.getLabel() + ' (' + relName + ')',
              refApiName,
              fieldDescribe.getName()
            )
          );
        }
      }

      options.sort();
    } catch (Exception e) {
      System.debug('Error getting parent relationships: ' + e.getMessage());
    }

    return options;
  }

  /**
   * Get objects filtered by role relative to the primary object:
   *   role = 'ChildQuery' / 'child'      -> child relationships
   *   role = 'Unrelated' / 'unrelated'   -> all accessible objects except primary, its children, and its parents
   */
  @AuraEnabled(cacheable=true)
  public static List<ObjectOption> getObjectsByRole(
    String primaryObjectApiName,
    String role
  ) {
    String normalizedRole = String.isBlank(role)
      ? ''
      : role.trim().toLowerCase();

    if (
      normalizedRole == 'child' ||
      normalizedRole == 'childquery' ||
      normalizedRole == 'child query'
    ) {
      List<RelationshipOption> rels = getChildRelationships(
        primaryObjectApiName
      );
      List<ObjectOption> opts = new List<ObjectOption>();
      for (RelationshipOption r : rels) {
        Schema.SObjectType t = Schema.getGlobalDescribe().get(r.childObject);
        if (t != null) {
          Schema.DescribeSObjectResult d = t.getDescribe();
          opts.add(
            new ObjectOption(
              d.getName(),
              d.getLabel() + ' (' + r.relationshipName + ')',
              d.getLabelPlural(),
              d.isCustom()
            )
          );
        }
      }
      return opts;
    }

    // unrelated: collect child + parent api names to EXCLUDE
    Set<String> related = new Set<String>{ primaryObjectApiName.toLowerCase() };
    for (RelationshipOption r : getChildRelationships(primaryObjectApiName)) {
      related.add(r.childObject.toLowerCase());
    }
    for (RelationshipOption r : getParentRelationships(primaryObjectApiName)) {
      related.add(r.childObject.toLowerCase());
    }

    List<ObjectOption> all = getAvailableObjects();
    List<ObjectOption> unrelated = new List<ObjectOption>();
    for (ObjectOption o : all) {
      if (!related.contains(o.apiName.toLowerCase())) {
        unrelated.add(o);
      }
    }
    return unrelated;
  }

  /**
   * Returns the correct standalone builder app URL for the current org.
   * In a managed package org the namespace prefix is 'zeroexport'; in a
   * no-namespace scratch org it defaults to 'c'. Detected from ApexClass
   * metadata so it works in all deployment scenarios without hardcoding.
   */
  @AuraEnabled(cacheable=true)
  public static String resolveBuilderAppUrl() {
    String base = URL.getOrgDomainUrl().toExternalForm();
    List<ApexClass> classes = [
      SELECT NamespacePrefix
      FROM ApexClass
      WHERE Name = 'DocIntentJsonParser'
      LIMIT 1
    ];
    String ns = (!classes.isEmpty() &&
      !String.isBlank(classes[0].NamespacePrefix))
      ? classes[0].NamespacePrefix
      : 'c';
    return base + '/' + ns + '/docIntentBuilderApp.app';
  }
}