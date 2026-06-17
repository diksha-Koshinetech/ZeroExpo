public with sharing class ZeroExportTimeUtil {
  // Returns a human-readable string describing how long until nextAllowed is reached.
  public static String remaining(DateTime nextAllowed) {
    Long msRemaining = nextAllowed.getTime() - System.now().getTime();
    if (msRemaining <= 0) {
      return '0 minutes';
    }

    Long totalMinutes = msRemaining / 60000;
    Long hours = totalMinutes / 60;
    Long minutes = Math.mod(totalMinutes, 60);

    String hourPart = hours > 0
      ? hours + (hours == 1 ? ' hour' : ' hours')
      : null;
    String minutePart = minutes > 0
      ? minutes + (minutes == 1 ? ' minute' : ' minutes')
      : null;

    if (hourPart != null && minutePart != null) {
      return hourPart + ' ' + minutePart;
    }
    if (hourPart != null) {
      return hourPart;
    }
    if (minutePart != null) {
      return minutePart;
    }
    return 'less than a minute';
  }
}