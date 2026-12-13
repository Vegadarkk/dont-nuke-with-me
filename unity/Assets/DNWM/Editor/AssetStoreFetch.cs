using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using UnityEditor;
using UnityEngine;

namespace DNWM.EditorTools
{
    // Downloads Asset Store packages owned by the signed-in user (ids listed in tools/asset_store_download.txt)
    // through the Package Manager's own download service, then imports them without dialogs.
    // Batch: -executeMethod DNWM.EditorTools.AssetStoreFetch.BatchDownload / BatchImport
    public static class AssetStoreFetch
    {
        const string Ns = "UnityEditor.PackageManager.UI.Internal.";
        static string ListPath => Path.GetFullPath(Path.Combine(Application.dataPath, "../../tools/asset_store_download.txt"));
        static Assembly Asm => typeof(EditorWindow).Assembly;

        static object Container()
        {
            var t = Asm.GetType(Ns + "ServicesContainer");
            for (var b = t; b != null; b = b.BaseType)
            {
                var p = b.GetProperty("instance", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static);
                if (p != null) return p.GetValue(null);
            }
            throw new Exception("ServicesContainer.instance not found");
        }

        static object Resolve(string typeName)
        {
            var c = Container();
            var t = Asm.GetType(Ns + typeName);
            if (t == null) return null;
            var m = c.GetType().GetMethod("Resolve", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance).MakeGenericMethod(t);
            return m.Invoke(c, null);
        }

        static List<long> Ids() => File.ReadAllText(ListPath).Split(new[] { ' ', '\n', '\r', '\t' }, StringSplitOptions.RemoveEmptyEntries)
            .Where(s => long.TryParse(s, out _)).Select(long.Parse).Distinct().ToList();

        static object dl;
        static List<long> pending;
        static double start, lastLog;

        static object connect;

        public static void BatchDownload()
        {
            connect = Resolve("IUnityConnectProxy") ?? Resolve("UnityConnectProxy");
            start = EditorApplication.timeSinceStartup;
            EditorApplication.update += WaitLogin;
        }

        static void WaitLogin()
        {
            var logged = (bool)connect.GetType().GetProperty("isUserLoggedIn").GetValue(connect);
            var t = EditorApplication.timeSinceStartup - start;
            if (!logged && t < 300) return;
            EditorApplication.update -= WaitLogin;
            Debug.Log($"[DNWM] logged in: {logged} after {(int)t} s");
            if (!logged) { EditorApplication.Exit(2); return; }
            dl = Resolve("IAssetStoreDownloadManager") ?? Resolve("AssetStoreDownloadManager");
            pending = Ids();
            Debug.Log("[DNWM] downloading " + pending.Count + " packages");
            var m = dl.GetType().GetMethod("Download", new[] { typeof(IEnumerable<long>) });
            Debug.Log("[DNWM] Download() returned " + m.Invoke(dl, new object[] { pending }));
            start = lastLog = EditorApplication.timeSinceStartup;
            EditorApplication.update += Poll;
        }

        static void Poll()
        {
            var now = EditorApplication.timeSinceStartup;
            int count = (int)dl.GetType().GetMethod("DownloadInProgressCount").Invoke(dl, null);
            if (now - lastLog > 30)
            {
                lastLog = now;
                Debug.Log($"[DNWM] in progress: {count} after {(int)(now - start)} s");
                foreach (var id in pending)
                {
                    var op = dl.GetType().GetMethod("GetDownloadOperation").Invoke(dl, new object[] { (long?)id });
                    if (op == null) continue;
                    var st = op.GetType().GetProperty("state").GetValue(op);
                    var err = op.GetType().GetProperty("errorMessage").GetValue(op);
                    var pct = op.GetType().GetProperty("progressPercentage").GetValue(op);
                    Debug.Log($"[DNWM]   {id} {st} {pct:0.00} {err}");
                }
            }
            if ((count == 0 && now - start > 20) || now - start > 7200)
            {
                EditorApplication.update -= Poll;
                Debug.Log("[DNWM] downloads finished after " + (int)(now - start) + " s");
                var paths = new List<string>();
                foreach (var id in pending)
                {
                    var op = dl.GetType().GetMethod("GetDownloadOperation").Invoke(dl, new object[] { (long?)id });
                    var path = op?.GetType().GetProperty("packageNewPath").GetValue(op) as string;
                    var err = op?.GetType().GetProperty("errorMessage").GetValue(op);
                    Debug.Log($"[DNWM] result {id} {path} {err}");
                    if (!string.IsNullOrEmpty(path) && File.Exists(path)) paths.Add(path);
                }
                File.WriteAllLines(Path.Combine(Application.dataPath, "../../tools/asset_store_downloaded.txt"), paths);
                foreach (var f in paths)
                {
                    Debug.Log("[DNWM] import " + f);
                    try { AssetDatabase.ImportPackage(f, false); } catch (Exception e) { Debug.LogError("[DNWM] import failed " + f + " " + e.Message); }
                }
                Debug.Log("[DNWM] imports done");
                EditorApplication.Exit(0);
            }
        }

        public static void BatchImport()
        {
            var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Unity", "Asset Store-5.x");
            var files = Directory.Exists(root) ? Directory.GetFiles(root, "*.unitypackage", SearchOption.AllDirectories) : new string[0];
            Debug.Log("[DNWM] " + files.Length + " packages in cache");
            foreach (var f in files)
            {
                Debug.Log("[DNWM] import " + f);
                AssetDatabase.ImportPackage(f, false);
            }
            AssetDatabase.Refresh();
            EditorApplication.Exit(0);
        }
    }
}
