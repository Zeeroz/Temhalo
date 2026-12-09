using System.Globalization;
using Microsoft.UI.Xaml;
using Microsoft.UI.Xaml.Automation;
using Microsoft.UI.Xaml.Controls;
using Microsoft.UI.Xaml.Media;
using Microsoft.UI.Xaml.Shapes;
using Temhalo.Presentation;
using Windows.Foundation;

namespace Temhalo.App.Controls;

internal static class Drawing
{
    public static Brush Brush(string key) => (Brush)Application.Current.Resources[key];
    public static void Line(Canvas canvas, double x1, double y1, double x2, double y2, string color, double thickness = 1)
        => canvas.Children.Add(new Line { X1 = x1, Y1 = y1, X2 = x2, Y2 = y2, Stroke = Brush(color), StrokeThickness = thickness });
    public static void Text(Canvas canvas, string value, double x, double y, string color = "TemhaloMutedBrush", double size = 12)
    {
        var text = new TextBlock { Text = value, FontSize = size, Foreground = Brush(color),
            FontFamily = (FontFamily)Application.Current.Resources["TemhaloMonoFont"], TextWrapping = TextWrapping.NoWrap };
        Canvas.SetLeft(text, x); Canvas.SetTop(text, y); canvas.Children.Add(text);
    }
}

/// <summary>Draws only real session samples. Missing samples remain gaps; stopped sessions are not fabricated.</summary>
public sealed class BitrateChart : Canvas
{
    private static readonly CultureInfo French = CultureInfo.GetCultureInfo("fr-FR");
    private IReadOnlyList<BitratePoint> _points = [];
    public BitrateChart() { Height = 178; SizeChanged += (_, _) => Draw(); }
    public void Update(IReadOnlyList<BitratePoint> points) { _points = points; Draw(); }
    private void Draw()
    {
        Children.Clear(); if (ActualWidth < 80) return;
        double right = ActualWidth - 6, top = 8, bottom = 142;
        double max = Math.Max(12, Math.Ceiling((_points.Count == 0 ? 0 : _points.Max(p => Math.Max(p.InputMbps, p.OutputMbps))) / 4) * 4);
        for (int i = 0; i <= 3; i++)
        {
            double y = top + (bottom - top) * i / 3;
            Drawing.Line(this, 34, y, right, y, "TemhaloRuleBrush");
            Drawing.Text(this, (max * (3 - i) / 3).ToString("0", French), 0, y - 7, size: 11);
        }
        Drawing.Text(this, "−60 s", 34, 152, size: 11);
        Drawing.Text(this, "0 s", right - 22, 152, size: 11);
        if (_points.Count == 0)
        {
            Drawing.Text(this, "En attente de mesures", 45, 65, size: 12);
            AutomationProperties.SetName(this, "Débits sur 60 secondes : en attente de mesures.");
            return;
        }
        double now = _points[^1].Seconds;
        for (int track = 0; track < 2; track++)
        {
            Polyline? line = null; double previous = double.NegativeInfinity;
            foreach (var point in _points)
            {
                if (point.Seconds - previous > 3 || line is null)
                {
                    line = new Polyline { Stroke = Drawing.Brush(track == 0 ? "TemhaloHaloBrush" : "TemhaloEchoBrush"), StrokeThickness = 2 };
                    if (track == 1) line.StrokeDashArray = new DoubleCollection { 4, 3 };
                    Children.Add(line);
                }
                line.Points.Add(new Point(34 + Math.Clamp((point.Seconds - now + 60) / 60, 0, 1) * (right - 34),
                    bottom - Math.Clamp((track == 0 ? point.InputMbps : point.OutputMbps) / max, 0, 1) * (bottom - top)));
                previous = point.Seconds;
            }
        }
        AutomationProperties.SetName(this, string.Format(French,
            "Débits sur 60 secondes, en mégabits par seconde. Entrée : {0:0.00}. Sortie : {1:0.00}.",
            _points[^1].InputMbps, _points[^1].OutputMbps));
    }
}
