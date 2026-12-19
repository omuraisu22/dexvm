package android.text.style;
public class URLSpan extends ClickableSpan {
    private final String url;
    public URLSpan(String u) { url = u; }
    public String getURL() { return url; }
    public void onClick(android.view.View w) {}
}
