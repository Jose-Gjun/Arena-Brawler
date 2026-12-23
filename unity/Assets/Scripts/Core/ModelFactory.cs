using UnityEngine;
namespace ArenaBrawler.Core
{
    // KayKit CC0 models from Resources, materials rebuilt at runtime
    // (FBX material paths are unreliable; ArenaLit shader ships via Resources).
    public static class ModelFactory
    {
        public static Material TexMat(string texName, Color tint)
        {
            var m = ShaderLib.Clone("ArenaLit", "Universal Render Pipeline/Lit");
            var tex = Resources.Load<Texture2D>("KayKit/" + texName);
            if (tex != null) { m.mainTexture = tex; if (m.HasProperty("_BaseMap")) m.SetTexture("_BaseMap", tex); }
            m.color = tint;
            if (m.HasProperty("_BaseColor")) m.SetColor("_BaseColor", tint);
            if (m.HasProperty("_Smoothness")) m.SetFloat("_Smoothness", 0.05f);
            if (m.HasProperty("_Metallic")) m.SetFloat("_Metallic", 0f);
            return m;
        }
        public static GameObject Spawn(string model, string tex, Color tint,
            Vector3 pos, float targetHeight, float yaw = 0f)
        {
            var prefab = Resources.Load<GameObject>("KayKit/" + model);
            if (prefab == null) { BootGuard.Log("MODEL MISSING KayKit/" + model); return null; }
            var go = Object.Instantiate(prefab);
            go.name = model;
            var mat = TexMat(tex, tint);
            foreach (var r in go.GetComponentsInChildren<Renderer>(true))
            {
                r.sharedMaterial = mat;
                r.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.On;
            }
            go.transform.position = pos;
            go.transform.rotation = Quaternion.Euler(0f, yaw, 0f);
            // auto-scale to target height from renderer bounds
            var bounds = new Bounds(pos, Vector3.zero); bool first = true;
            foreach (var r in go.GetComponentsInChildren<Renderer>(true))
            { if (first) { bounds = r.bounds; first = false; } else bounds.Encapsulate(r.bounds); }
            if (bounds.size.y > 0.01f)
            {
                float s = targetHeight / bounds.size.y;
                go.transform.localScale *= s;
                go.transform.position = new Vector3(pos.x, pos.y - (bounds.min.y - pos.y) * s, pos.z);
            }
            BootGuard.Log("Spawned " + model + " h=" + bounds.size.y.ToString("F2"));
            return go;
        }
        public static void BlobShadow(Transform parent, float radius)
        {
            var disc = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            disc.name = "BlobShadow";
            var col = disc.GetComponent<Collider>(); if (col != null) Object.Destroy(col);
            disc.transform.SetParent(parent, false);
            disc.transform.localPosition = new Vector3(0f, 0.03f, 0f);
            disc.transform.localScale = new Vector3(radius * 2f, 0.02f, radius * 2f);
            var m = ShaderLib.Clone("ArenaUnlit", "Universal Render Pipeline/Unlit");
            m.color = new Color(0f, 0f, 0f, 0.45f);
            disc.GetComponent<MeshRenderer>().sharedMaterial = m;
        }
        public static void Halo(Transform parent, Color color, float y, float scale)
        {
            // fake glow sprite (Low preset: no bloom) - additive unlit sphere shell
            var s = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            s.name = "FakeHalo";
            var col = s.GetComponent<Collider>(); if (col != null) Object.Destroy(col);
            s.transform.SetParent(parent, false);
            s.transform.localPosition = new Vector3(0f, y, 0f);
            s.transform.localScale = Vector3.one * scale;
            var m = ShaderLib.Clone("ArenaUnlit", "Universal Render Pipeline/Unlit");
            color.a = 0.18f; m.color = color;
            s.GetComponent<MeshRenderer>().sharedMaterial = m;
        }
    }
}
