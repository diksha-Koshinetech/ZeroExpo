// Post-install handler for the ZeroExport managed package.
// Runs automatically after every package installation or upgrade.
// Sends a welcome/confirmation email to the installing user with org details and support links.
// Installation must never fail because of email errors — all messaging logic is wrapped in a catch block.
public with sharing class ZeroExportPostInstallHandler implements InstallHandler {
  private static final String SUPPORT_EMAIL = 'support@zeroexport.io';
  private static final String DOCS_URL = 'https://zeroexport.io/getting-started';
  private static final String FEEDBACK_URL = 'https://zeroexport.io/feedback';

  public void onInstall(InstallContext context) {
    if (context.previousVersion() == null) {
      try {
        ZeroExportTemplateContentLibrary.initializeDemoTemplates();
      } catch (Exception e) {
        System.debug(
          LoggingLevel.ERROR,
          'ZeroExportPostInstallHandler: demo template init failed — ' +
          e.getMessage()
        );
      }
    }

    try {
      sendInstallNotification(context);
    } catch (Exception e) {
      System.debug(
        LoggingLevel.ERROR,
        'ZeroExportPostInstallHandler: email failed — ' + e.getMessage()
      );
    }
  }

  private static void sendInstallNotification(InstallContext context) {
    String orgId = String.valueOf(context.organizationId());
    Id installerUserId = context.installerId();
    String installerEmail = resolveUserEmail(installerUserId);
    Boolean isSandbox = resolveIsSandbox();

    if (String.isBlank(installerEmail)) {
      return;
    }

    String subject = 'ZeroExport is now installed in your org';
    String htmlBody = buildEmailBody(orgId, installerEmail, isSandbox);

    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
    mail.setToAddresses(new List<String>{ installerEmail });
    mail.setReplyTo(SUPPORT_EMAIL);
    mail.setSenderDisplayName('ZeroExport Support');
    mail.setSubject(subject);
    mail.setHtmlBody(htmlBody);
    mail.setSaveAsActivity(false);

    Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
  }

  // SYSTEM_MODE required — post-install runs before permission sets are assigned.
  private static String resolveUserEmail(Id userId) {
    if (userId == null) {
      return null;
    }
    List<User> users = [
      SELECT Email
      FROM User
      WHERE Id = :userId
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    return users.isEmpty() ? null : users[0].Email;
  }

  // Returns true if the installing org is a sandbox or scratch org.
  private static Boolean resolveIsSandbox() {
    try {
      List<Organization> orgs = [
        SELECT IsSandbox
        FROM Organization
        WITH USER_MODE
        LIMIT 1
      ];
      return orgs.isEmpty() ? false : orgs[0].IsSandbox;
    } catch (Exception ignored) {
      return false;
    }
  }

  private static String buildEmailBody(
    String orgId,
    String installerEmail,
    Boolean isSandbox
  ) {
    return '<html>' +
      '<body style="font-family: Arial, sans-serif; color: #1f2937; max-width: 600px; margin: 0 auto;">' +
      '<h2 style="color: #0176D3; margin-bottom: 4px;">ZeroExport is now installed</h2>' +
      '<p style="margin-top: 4px; color: #6b7280;">Thank you for installing ZeroExport. Here are your installation details:</p>' +
      '<table style="border-collapse: collapse; width: 100%; margin: 16px 0; font-size: 14px;">' +
      '<tr style="background: #f3f4f6;">' +
      '  <td style="padding: 10px 12px; font-weight: bold; width: 130px; border: 1px solid #e5e7eb;">Org ID</td>' +
      '  <td style="padding: 10px 12px; font-family: monospace; border: 1px solid #e5e7eb;">' +
      orgId +
      '</td>' +
      '</tr>' +
      '<tr style="background: #f3f4f6;">' +
      '  <td style="padding: 10px 12px; font-weight: bold; border: 1px solid #e5e7eb;">Org Type</td>' +
      '  <td style="padding: 10px 12px; border: 1px solid #e5e7eb;">' +
      (isSandbox ? 'Sandbox / Scratch Org' : 'Production') +
      '</td>' +
      '</tr>' +
      '</table>' +
      '<h3 style="margin-bottom: 8px;">Get started</h3>' +
      '<ul style="line-height: 1.8; padding-left: 20px;">' +
      '  <li><a href="' +
      DOCS_URL +
      '" style="color: #0176D3;">Getting Started Guide</a></li>' +
      '  <li><a href="' +
      FEEDBACK_URL +
      '" style="color: #0176D3;">Share Feedback</a></li>' +
      '</ul>' +
      '<p style="margin-top: 24px; color: #6b7280; font-size: 12px;">' +
      'Questions? Reply to this email or reach us at ' +
      '<a href="mailto:' +
      SUPPORT_EMAIL +
      '" style="color: #0176D3;">' +
      SUPPORT_EMAIL +
      '</a>.' +
      '</p>' +
      '</body></html>';
  }
}