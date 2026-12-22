using System.Collections.Generic;
using UnityEngine;

namespace ArenaBrawler.Audio
{
    // Procedural cues, zero audio assets. Distinct pitch shape per verb.
    public sealed class SynthAudio : MonoBehaviour
    {
        private static SynthAudio _instance;
        private readonly Dictionary<string, AudioClip> _clips = new Dictionary<string, AudioClip>();
        private AudioSource[] _sources;
        private int _next;
        public static float Volume = 0.8f;

        public static void Play(string cue, float pitchJitter = 0.06f)
        {
            if (_instance == null)
            {
                var go = new GameObject("SynthAudio");
                DontDestroyOnLoad(go);
                _instance = go.AddComponent<SynthAudio>();
                _instance.Build();
            }
            AudioClip clip;
            if (!_instance._clips.TryGetValue(cue, out clip)) return;
            var src = _instance._sources[_instance._next];
            _instance._next = (_instance._next + 1) % _instance._sources.Length;
            src.clip = clip;
            src.pitch = 1f + Random.Range(-pitchJitter, pitchJitter);
            src.volume = Volume;
            src.Play();
        }

        private void Build()
        {
            _sources = new AudioSource[8];
            for (int i = 0; i < _sources.Length; i++)
            {
                _sources[i] = gameObject.AddComponent<AudioSource>();
                _sources[i].playOnAwake = false;
                _sources[i].spatialBlend = 0f;
            }
            _clips["swing"] = Sweep(900f, 300f, 0.12f, 0.35f, false);
            _clips["swingHeavy"] = Sweep(500f, 120f, 0.22f, 0.5f, false);
            _clips["hit"] = Sweep(220f, 60f, 0.10f, 0.6f, true);
            _clips["dash"] = Sweep(340f, 85f, 0.18f, 0.4f, true);      // falling whoosh
            _clips["vacuum"] = Sweep(170f, 980f, 0.35f, 0.4f, false);  // rising suck, opposite of dash
            _clips["parry"] = Sweep(1900f, 2400f, 0.16f, 0.55f, false); // bright clang
            _clips["parryReady"] = Sweep(900f, 1200f, 0.07f, 0.25f, false);
            _clips["hurt"] = Sweep(300f, 140f, 0.16f, 0.55f, true);
            _clips["telegraph"] = Sweep(660f, 660f, 0.09f, 0.3f, false);
            _clips["erupt"] = Sweep(120f, 40f, 0.35f, 0.8f, true);
            _clips["shard"] = Sweep(1500f, 900f, 0.12f, 0.3f, false);
            _clips["death"] = Sweep(400f, 50f, 0.7f, 0.6f, false);
            _clips["click"] = Sweep(800f, 800f, 0.05f, 0.3f, false);
        }

        private static AudioClip Sweep(float fromHz, float toHz, float seconds, float amp, bool noise)
        {
            const int rate = 22050;
            int samples = Mathf.CeilToInt(rate * seconds);
            var data = new float[samples];
            float phase = 0f;
            var rng = new System.Random(12345);
            for (int i = 0; i < samples; i++)
            {
                float t = i / (float)samples;
                float hz = Mathf.Lerp(fromHz, toHz, t);
                phase += 2f * Mathf.PI * hz / rate;
                float env = (1f - t) * Mathf.Min(1f, t * 12f);
                float wave = Mathf.Sin(phase);
                if (noise) wave = wave * 0.5f + ((float)rng.NextDouble() * 2f - 1f) * 0.5f;
                data[i] = wave * env * amp;
            }
            var clip = AudioClip.Create("cue", samples, 1, rate, false);
            clip.SetData(data, 0);
            return clip;
        }
    }
}
