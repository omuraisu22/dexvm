package android.text.style;
public abstract class ClickableSpan extends CharacterStyle implements UpdateAppearance {
    public abstract void onClick(android.view.View w);
    public void updateDrawState(android.text.TextPaint tp) { tp.setUnderlineText(true); }
}
