public with sharing class ZeroExportPlanConfig {
  // Plan tier codes: 1=FREE, 2=Starter, 3=Growth, 4=Enterprise
  public static final Integer TIER_FREE = 1;
  public static final Integer TIER_STARTER = 2;
  public static final Integer TIER_GROWTH = 3;
  public static final Integer TIER_ENTERPRISE = 4;

  // FREE plan defaults — used when FMA parameters are null (scratch orgs, pre-LMO)
  private static final Integer DEFAULT_PLAN_TIER = TIER_FREE;
  private static final Integer DEFAULT_MAX_ACTIVE_TEMPLATES = 1;
  private static final Boolean DEFAULT_HAS_UNLIMITED = false;
  private static final Boolean DEFAULT_IS_SPECIAL_CUSTOMER = false;

  public Integer planTier;
  public Integer maxActiveTemplates;
  public Boolean hasUnlimitedTemplates;
  public Boolean isSpecialCustomer;

  public static ZeroExportPlanConfig load() {
    ZeroExportPlanConfig config = new ZeroExportPlanConfig();

    Integer tier = FeatureManagement.checkPackageIntegerValue('PlanTier');
    Integer maxTemplates = FeatureManagement.checkPackageIntegerValue(
      'MaxActiveTemplates'
    );
    Boolean unlimited = FeatureManagement.checkPackageBooleanValue(
      'HasUnlimitedTemplates'
    );
    Boolean special = FeatureManagement.checkPackageBooleanValue(
      'IsSpecialCustomer'
    );

    config.planTier = tier != null ? tier : DEFAULT_PLAN_TIER;
    config.maxActiveTemplates = maxTemplates != null
      ? maxTemplates
      : DEFAULT_MAX_ACTIVE_TEMPLATES;
    config.hasUnlimitedTemplates = unlimited != null
      ? unlimited
      : DEFAULT_HAS_UNLIMITED;
    config.isSpecialCustomer = special != null
      ? special
      : DEFAULT_IS_SPECIAL_CUSTOMER;

    return config;
  }

  public String planLabel() {
    if (planTier == TIER_STARTER) {
      return 'Starter';
    }
    if (planTier == TIER_GROWTH) {
      return 'Growth';
    }
    if (planTier == TIER_ENTERPRISE) {
      return 'Enterprise';
    }
    return 'FREE';
  }
}