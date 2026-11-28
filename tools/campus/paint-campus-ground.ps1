param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Output
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing.Common
if (!('LivaIslandGround' -as [type])) {
    $drawing = [System.Drawing.Bitmap].Assembly.Location
    $folder = Split-Path -LiteralPath $drawing
    $refs = @($drawing,[System.Drawing.Color].Assembly.Location,
        (Join-Path $folder 'System.Private.Windows.Core.dll'),(Join-Path $folder 'System.Private.Windows.GdiPlus.dll'))
    Add-Type -ReferencedAssemblies $refs -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;

public static class LivaIslandGround
{
    private static readonly double[,] Paths = {
        {126,120.45,190,120.45,3.45}, {190,120.45,194,144,3.0},
        {152,123,151,152,2.5}, {151,152,145,170,2.6}, {145,170,113,185,2.65},
        {111,123,152,123,2.8}, {105,106,105,137,2.5},
        {107,145,106,169,2.7}, {106,169,97,183.21,2.5},
        {97,183.21,89.6,181.2,2.7}, {98.1,184,99.6,204,2.4},
        {63,102,62,164,2.85}, {62,163,93,170,2.65}, {52,184,90,213,2.65},
        {166,108,164,92,2.6}, {197,151,214,153,2.75},
        {214,153,217,191,2.6}, {153,201,220,201,2.65}, {195,185,200,204,2.5}
    };

    private static double Smooth(double lo, double hi, double n)
    {
        double t = Math.Clamp((n-lo)/(hi-lo),0,1);
        return t*t*(3-2*t);
    }

    private static double Trail(double x, double z, int i)
    {
        double ax=Paths[i,0], az=Paths[i,1], dx=Paths[i,2]-ax, dz=Paths[i,3]-az;
        double t=Math.Clamp(((x-ax)*dx+(z-az)*dz)/(dx*dx+dz*dz),0,1);
        double u=x-ax-dx*t, v=z-az-dz*t;
        return 1-Smooth(Paths[i,4]-.30,Paths[i,4]+.65,Math.Sqrt(u*u+v*v));
    }

    private static int Channel(double n) { return (int)Math.Round(Math.Clamp(n,0,255)); }

    public static void Write(string original, string output)
    {
        using (Bitmap source=new Bitmap(original))
        using (Bitmap result=new Bitmap(source.Width,source.Height,PixelFormat.Format32bppArgb))
        {
            for (int row=0;row<source.Height;row++)
            for (int column=0;column<source.Width;column++)
            {
                Color stone=source.GetPixel(column,row);
                double x=256.0*column/(source.Width-1), z=256.0*(source.Height-1-row)/(source.Height-1);
                double edge=Math.Min(Math.Min(x-28,235-x),Math.Min(z-76,232-z));
                double coverage=Smooth(-2,12,edge+2*Math.Sin(x*.135+z*.041));
                if (coverage<.003) { result.SetPixel(column,row,stone); continue; }
                double road=0;
                for (int i=0;i<Paths.GetLength(0);i++) road=Math.Max(road,Trail(x,z,i));
                double gate=Math.Pow((x-141.0)/12.0,2)+Math.Pow((z-120.45)/10.8,2);
                double tier=Math.Pow((x-201.3)/11.0,2)+Math.Pow((z-151.0)/8.1,2);
                road=Math.Max(road,1-Smooth(.68,1.16,Math.Min(gate,tier)));
                double raw=(stone.R+stone.G+stone.B)/3.0-212;
                double mottling=3.8*Math.Sin(x*.143+z*.077)+2.5*Math.Cos(z*.544-x*.092)+raw*.48;
                double blend=coverage*(1-road);
                double lightGrid=(Math.Abs(x*.83-Math.Round(x*.83))<.025 || Math.Abs(z*1.08-Math.Round(z*1.08))<.023)?-7:0;
                double r=stone.R+road*(1.5+lightGrid), g=stone.G+road*(-1+lightGrid), b=stone.B+road*(-11+lightGrid);
                result.SetPixel(column,row,Color.FromArgb(stone.A,
                  Channel(r+(137+mottling-r)*blend),Channel(g+(166+mottling-g)*blend),Channel(b+(94+mottling-b)*blend)));
            }
            result.Save(output,ImageFormat.Png);
        }
    }
}
'@
}
[LivaIslandGround]::Write((Resolve-Path -LiteralPath $Source).Path,
    [IO.Path]::GetFullPath($Output,(Get-Location).Path))
