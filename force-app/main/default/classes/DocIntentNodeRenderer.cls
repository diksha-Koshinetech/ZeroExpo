/**
 * Strategy interface for rendering a JSON node list to an inner-body HTML string.
 *
 * Allows DocIntentDocument (in api/) to accept header/footer as structured
 * JSON node lists and defer rendering to build time, without creating a
 * dependency on DocIntentJsonParser (in ui/controllers/).
 *
 * DocIntentJsonParser provides the concrete implementation via its private
 * RunningElementRenderer inner class, which delegates to buildRunningHtml().
 */
public interface DocIntentNodeRenderer {
  /**
   * Renders the given JSON node list to an inner-body HTML string suitable
   * for embedding in a running header or footer div.
   */
  String renderNodesToHtml(List<Object> nodes);
}