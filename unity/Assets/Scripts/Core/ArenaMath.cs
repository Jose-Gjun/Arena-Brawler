using System;

namespace ArenaBrawler.Core
{
    // Pure math, no UnityEngine: unit-testable outside Unity.
    public static class ArenaMath
    {
        public static bool InSector(float px, float pz, float ox, float oz,
            float dirX, float dirZ, float range, float halfAngleDeg)
        {
            float dx = px - ox, dz = pz - oz;
            float distSq = dx * dx + dz * dz;
            if (distSq > range * range) return false;
            if (distSq < 0.0001f) return true;
            float dist = (float)Math.Sqrt(distSq);
            float dot = (dx * dirX + dz * dirZ) / dist;
            float cosHalf = (float)Math.Cos(halfAngleDeg * Math.PI / 180.0);
            return dot >= cosHalf;
        }

        // Rectangle telegraph: origin, forward dir, length ahead, half width.
        // Same numbers drive the drawn mesh and the damage check (exact area).
        public static bool InRect(float px, float pz, float ox, float oz,
            float dirX, float dirZ, float length, float halfWidth)
        {
            float dx = px - ox, dz = pz - oz;
            float ahead = dx * dirX + dz * dirZ;
            float side = -dx * dirZ + dz * dirX;
            return ahead >= 0f && ahead <= length && Math.Abs(side) <= halfWidth;
        }

        public static float Clamp(float v, float lo, float hi)
        {
            return v < lo ? lo : (v > hi ? hi : v);
        }
    }

    // 120ms input buffer, pure logic with injected clock.
    public sealed class InputBuffer
    {
        public const float WindowSeconds = 0.120f;
        private float _pressedAt = -10f;
        private bool _held;

        public void Press(float now) { _pressedAt = now; _held = true; }
        public void Release() { _held = false; }
        public bool Held { get { return _held; } }

        // True if a press happened inside the buffer window; consumes it.
        public bool Consume(float now)
        {
            if (now - _pressedAt <= WindowSeconds)
            {
                _pressedAt = -10f;
                return true;
            }
            return false;
        }

        public bool Peek(float now)
        {
            return now - _pressedAt <= WindowSeconds;
        }

        public void Clear() { _pressedAt = -10f; }
    }

    // Combo timing table: windup / active / recovery per swing (seconds).
    public struct SwingData
    {
        public float Windup, Active, Recovery, Damage, Range, HalfAngleDeg, Lunge;
        public SwingData(float w, float a, float r, float dmg, float range, float halfAngle, float lunge)
        {
            Windup = w; Active = a; Recovery = r; Damage = dmg;
            Range = range; HalfAngleDeg = halfAngle; Lunge = lunge;
        }
        public float Total { get { return Windup + Active + Recovery; } }
    }

    public static class ComboTable
    {
        public static readonly SwingData[] Swings = new SwingData[]
        {
            new SwingData(0.10f, 0.10f, 0.16f, 12f, 2.3f, 65f, 2.2f),
            new SwingData(0.10f, 0.10f, 0.16f, 13f, 2.3f, 65f, 2.2f),
            new SwingData(0.16f, 0.12f, 0.30f, 22f, 2.6f, 80f, 3.4f), // finisher
        };
        // Hitstop ladder (seconds of near-freeze), scaled by swing index.
        public static readonly float[] Hitstop = new float[] { 0.035f, 0.045f, 0.09f };
        public const float CleaveHitstop = 0.10f;
        public const float ParryHitstop = 0.07f;
    }
}
