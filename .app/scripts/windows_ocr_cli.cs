using System;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using Windows.Graphics.Imaging;
using Windows.Media.Ocr;
using Windows.Storage;
using Windows.Storage.Streams;

internal static class Program
{
    private static int Main(string[] args)
    {
        Console.OutputEncoding = new UTF8Encoding(false);
        Console.InputEncoding = new UTF8Encoding(false);
        return MainAsync(args).GetAwaiter().GetResult();
    }

    private static async Task<int> MainAsync(string[] args)
    {
        if (args.Length == 0)
        {
            Console.Error.WriteLine("usage: windows_ocr_cli.exe <image-path> [image-path...]");
            return 1;
        }

        var engine = OcrEngine.TryCreateFromUserProfileLanguages();
        if (engine == null)
        {
            Console.Error.WriteLine("Windows OCR engine is unavailable.");
            return 2;
        }

        for (var i = 0; i < args.Length; i += 1)
        {
            var path = Path.GetFullPath(args[i]);
            if (!File.Exists(path))
            {
                Console.Error.WriteLine($"Missing file: {path}");
                return 3;
            }

            var text = await OcrImageAsync(path, engine);
            if (args.Length > 1)
            {
                Console.WriteLine($"=== {Path.GetFileName(path)} ===");
            }
            Console.WriteLine(text);
            if (i < args.Length - 1)
            {
                Console.WriteLine();
            }
        }

        return 0;
    }

    private static async Task<string> OcrImageAsync(string path, OcrEngine engine)
    {
        var file = await System.WindowsRuntimeSystemExtensions.AsTask(StorageFile.GetFileFromPathAsync(path));
        IRandomAccessStream stream = null;
        try
        {
            stream = await System.WindowsRuntimeSystemExtensions.AsTask(file.OpenAsync(FileAccessMode.Read));
            var decoder = await System.WindowsRuntimeSystemExtensions.AsTask(BitmapDecoder.CreateAsync(stream));
            var bitmap = await System.WindowsRuntimeSystemExtensions.AsTask(decoder.GetSoftwareBitmapAsync());
            var result = await System.WindowsRuntimeSystemExtensions.AsTask(engine.RecognizeAsync(bitmap));
            return NormalizeText(result.Text);
        }
        finally
        {
            if (stream != null)
            {
                stream.Dispose();
            }
        }
    }

    private static string NormalizeText(string text)
    {
        if (string.IsNullOrWhiteSpace(text))
        {
            return string.Empty;
        }

        return text.Replace("\r\n", "\n").Trim();
    }
}
