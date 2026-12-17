using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Controls;
using Windows.Foundation;

namespace Temhalo.App.Controls;

/// <summary>A setting's explanation and editor share a row, then stack at compact widths.</summary>
public sealed class SettingRow : Panel
{
    public double EditorWidth { get; set; } = 260;
    private const double Gap = 24, Threshold = 580;
    protected override Size MeasureOverride(Size size)
    {
        double availableWidth = double.IsInfinity(size.Width) ? Threshold + EditorWidth + Gap : size.Width;
        if (Children.Count != 2) return new Size(double.IsInfinity(size.Width) ? 0 : availableWidth, 0);
        bool wide = availableWidth >= Threshold;
        double leftWidth = Math.Max(0, wide ? availableWidth - EditorWidth - Gap : availableWidth);
        double rightWidth = Math.Max(0, wide ? EditorWidth : availableWidth);
        Children[0].Measure(new Size(leftWidth, double.PositiveInfinity));
        Children[1].Measure(new Size(rightWidth, double.PositiveInfinity));
        double measuredWidth = double.IsInfinity(size.Width)
            ? (wide ? Children[0].DesiredSize.Width + Gap + Children[1].DesiredSize.Width : Math.Max(Children[0].DesiredSize.Width, Children[1].DesiredSize.Width))
            : availableWidth;
        return new Size(measuredWidth, wide ? Math.Max(Children[0].DesiredSize.Height, Children[1].DesiredSize.Height)
            : Children[0].DesiredSize.Height + 12 + Children[1].DesiredSize.Height);
    }
    protected override Size ArrangeOverride(Size size)
    {
        if (Children.Count != 2) return size;
        bool wide = size.Width >= Threshold;
        Children[0].Arrange(new Rect(0, wide ? (size.Height - Children[0].DesiredSize.Height) / 2 : 0,
            Math.Max(0, wide ? size.Width - EditorWidth - Gap : size.Width), Children[0].DesiredSize.Height));
        Children[1].Arrange(new Rect(wide ? Math.Max(0, size.Width - EditorWidth) : 0,
            wide ? (size.Height - Children[1].DesiredSize.Height) / 2 : Children[0].DesiredSize.Height + 12,
            wide ? EditorWidth : size.Width, Children[1].DesiredSize.Height));
        return size;
    }
}

/// <summary>Content-width layout; collapses without relying on the desktop width.</summary>
public sealed class AdaptiveColumns : Panel
{
    public int Columns { get; set; } = 2;
    public double Threshold { get; set; } = 920;
    public double Spacing { get; set; } = 24;
    private int Count(double width) => width >= Threshold ? Math.Max(1, Columns) : 1;
    protected override Size MeasureOverride(Size size)
    {
        var visible = Children.Where(c => c.Visibility != Visibility.Collapsed).ToList();
        double availableWidth = double.IsInfinity(size.Width) ? Math.Max(Threshold, 960) : size.Width;
        int count = Count(availableWidth);
        double cell = Math.Max(0, (availableWidth - (count - 1) * Spacing) / count), height = 0;
        for (int start = 0; start < visible.Count; start += count)
        {
            double row = 0;
            for (int i = start; i < Math.Min(start + count, visible.Count); i++)
            { visible[i].Measure(new Size(cell, double.PositiveInfinity)); row = Math.Max(row, visible[i].DesiredSize.Height); }
            height += row + (start == 0 ? 0 : Spacing);
        }
        return new Size(double.IsInfinity(size.Width) ? Math.Min(availableWidth, count * cell + (count - 1) * Spacing) : availableWidth, height);
    }
    protected override Size ArrangeOverride(Size size)
    {
        var visible = Children.Where(c => c.Visibility != Visibility.Collapsed).ToList();
        int count = Count(size.Width); double cell = Math.Max(0, (size.Width - (count - 1) * Spacing) / count), y = 0;
        for (int start = 0; start < visible.Count; start += count)
        {
            double row = 0;
            for (int i = start; i < Math.Min(start + count, visible.Count); i++) row = Math.Max(row, visible[i].DesiredSize.Height);
            for (int i = start; i < Math.Min(start + count, visible.Count); i++) visible[i].Arrange(new Rect((i - start) * (cell + Spacing), y, cell, row));
            y += row + Spacing;
        }
        return size;
    }
}

/// <summary>Measures each native control at its natural width; long French labels never share a fixed cell.</summary>
public sealed class WrapPanel : Panel
{
    public double Spacing { get; set; } = 8;
    protected override Size MeasureOverride(Size availableSize)
    {
        double x = 0, y = 0, row = 0, width = 0;
        foreach (UIElement child in Children)
        {
            if (child.Visibility == Visibility.Collapsed) continue;
            child.Measure(new Size(availableSize.Width, double.PositiveInfinity));
            Size size = child.DesiredSize;
            if (x > 0 && x + size.Width > availableSize.Width) { width = Math.Max(width, x - Spacing); x = 0; y += row + Spacing; row = 0; }
            x += size.Width + Spacing; row = Math.Max(row, size.Height);
        }
        return new Size(Math.Max(width, Math.Max(0, x - Spacing)), y + row);
    }
    protected override Size ArrangeOverride(Size finalSize)
    {
        var rows = new List<(List<UIElement> Items, double Height)>();
        var current = new List<UIElement>();
        double x = 0, rowHeight = 0;
        foreach (UIElement child in Children)
        {
            if (child.Visibility == Visibility.Collapsed) continue;
            Size size = child.DesiredSize;
            if (x > 0 && x + size.Width > finalSize.Width)
            {
                rows.Add((current, rowHeight));
                current = [];
                x = 0; rowHeight = 0;
            }
            current.Add(child);
            x += size.Width + Spacing;
            rowHeight = Math.Max(rowHeight, size.Height);
        }
        if (current.Count > 0) rows.Add((current, rowHeight));

        double y = 0;
        foreach (var (items, height) in rows)
        {
            double cx = 0;
            foreach (UIElement child in items)
            {
                Size size = child.DesiredSize;
                double w = Math.Min(size.Width, finalSize.Width);
                double h = size.Height;
                double offsetY = 0;
                if (child is FrameworkElement fe)
                {
                    if (fe.VerticalAlignment == VerticalAlignment.Center) offsetY = (height - h) / 2;
                    else if (fe.VerticalAlignment == VerticalAlignment.Bottom) offsetY = height - h;
                    else if (fe.VerticalAlignment == VerticalAlignment.Stretch) h = height;
                }
                child.Arrange(new Rect(cx, y + offsetY, w, h));
                cx += size.Width + Spacing;
            }
            y += height + Spacing;
        }
        return finalSize;
    }
}
