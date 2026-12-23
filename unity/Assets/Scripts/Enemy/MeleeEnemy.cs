using ArenaBrawler.Audio;
using ArenaBrawler.Core;
using UnityEngine;

namespace ArenaBrawler.Enemy
{
    // One readable melee enemy: chase, stop, big windup + exact sector
    // telegraph (0.65s), strike, recover. No adds, no surprise hits.
    public sealed class MeleeEnemy : MonoBehaviour
    {
        public float MoveSpeed = 2.6f;
        public float AttackRange = 2.1f;
        public float WindupSeconds = 0.65f;
        public float Damage = 14f;
        public float HalfAngleDeg = 55f;
        public string DisplayName = "Arena Brute";

        private enum State { Chase, Windup, Strike, Recover, Dead }
        private State _state = State.Chase;
        private float _stateT;
        private Health _health;
        private Transform _weaponPivot;
        private GameObject _telegraph;
        private Vector3 _strikeDir;

        private void Awake()
        {
            _health = GetComponent<Health>();
            _weaponPivot = transform.Find("WeaponPivot");
            _telegraph = Telegraph.Sector(AttackRange + 0.4f, HalfAngleDeg,
                new Color(1f, 0.3f, 0.15f, 0.5f));
            _health.OnDied += h =>
            {
                _state = State.Dead;
                GameState.Kills++;
                GameState.KillerName = DisplayName;
                BurstPool.Burst(transform.position + Vector3.up, Color.gray, 24);
                SynthAudio.Play("death");
                gameObject.SetActive(false);
                _telegraph.SetActive(false);
            };
        }

        private void Update()
        {
            if (GameState.Paused || GameState.Loading || _state == State.Dead) return;
            var player = GameState.PlayerTransform;
            if (player == null || GameState.PlayerDead) return;
            float dt = Time.deltaTime;
            Vector3 toPlayer = player.position - transform.position;
            toPlayer.y = 0f;
            float dist = toPlayer.magnitude;

            switch (_state)
            {
                case State.Chase:
                    if (dist > 0.01f)
                        transform.rotation = Quaternion.LookRotation(toPlayer.normalized);
                    if (dist > AttackRange * 0.85f)
                        transform.position += toPlayer.normalized * MoveSpeed * dt;
                    else
                    {
                        _state = State.Windup; { var fa = GetComponent<ArenaBrawler.Core.FighterAnim>(); if (fa != null) fa.Play("Attack", WindupSeconds + 0.3f); }
                        _stateT = WindupSeconds;
                        _strikeDir = toPlayer.normalized;
                        _telegraph.transform.position = transform.position + Vector3.up * 0.06f;
                        _telegraph.transform.rotation = Quaternion.LookRotation(_strikeDir);
                        _telegraph.SetActive(true);
                        SynthAudio.Play("telegraph");
                    }
                    break;
                case State.Windup:
                    _stateT -= dt;
                    if (_weaponPivot != null)
                        _weaponPivot.localRotation = Quaternion.Euler(
                            Mathf.Lerp(0f, -95f, 1f - _stateT / WindupSeconds), 0f, 0f);
                    if (_stateT <= 0f)
                    {
                        _state = State.Strike;
                        _stateT = 0.12f;
                        _telegraph.SetActive(false);
                        if (_weaponPivot != null)
                            _weaponPivot.localRotation = Quaternion.Euler(55f, 0f, 0f);
                        SynthAudio.Play("swingHeavy");
                        // exact area: same sector numbers as the drawn telegraph
                        if (ArenaMath.InSector(player.position.x, player.position.z,
                                transform.position.x, transform.position.z,
                                _strikeDir.x, _strikeDir.z,
                                AttackRange + 0.4f, HalfAngleDeg))
                        {
                            GameState.KillerName = DisplayName;
                            GameState.PlayerHealth.TakeDamage(Damage, transform.position, 5f);
                        }
                    }
                    break;
                case State.Strike:
                    _stateT -= dt;
                    if (_stateT <= 0f) { _state = State.Recover; _stateT = 0.9f; }
                    break;
                case State.Recover:
                    _stateT -= dt;
                    if (_weaponPivot != null)
                        _weaponPivot.localRotation = Quaternion.identity;
                    if (_stateT <= 0f) _state = State.Chase;
                    break;
            }
        }
    }

    // Parryable shard: flies straight, E parry turns it blue and sends it back.
    public sealed class Projectile : MonoBehaviour
    {
        public float Speed = 11f;
        public float Damage = 12f;
        public bool Friendly;
        public Vector3 Dir;
        private float _life = 4f;
        private MeshRenderer _renderer;

        private void Awake() { _renderer = GetComponent<MeshRenderer>(); }

        private void Update()
        {
            if (GameState.Paused) return;
            float dt = Time.deltaTime;
            _life -= dt;
            if (_life <= 0f) { Destroy(gameObject); return; }
            transform.position += Dir * Speed * dt;

            if (!Friendly)
            {
                var player = GameState.PlayerTransform;
                if (player == null) return;
                float d = Vector3.Distance(transform.position,
                    player.position + Vector3.up * 1f);
                if (d < 1.1f)
                {
                    var pc = player.GetComponent<Player.PlayerController>();
                    if (pc != null && pc.Parrying)
                    {
                        Friendly = true;
                        Dir = pc.AimDir;
                        Speed = 16f;
                        if (_renderer != null)
                            _renderer.sharedMaterial = PrimitiveFactory.Mat(Color.cyan);
                        pc.OnParrySuccess();
                        return;
                    }
                    if (d < 0.7f)
                    {
                        GameState.KillerName = "Bone Shard";
                        GameState.PlayerHealth.TakeDamage(Damage, transform.position, 3f);
                        Destroy(gameObject);
                    }
                }
            }
            else
            {
                foreach (var c in GameState.Combatants)
                {
                    if (c.Faction != Faction.Enemy || !c.Alive) continue;
                    if (Vector3.Distance(transform.position, c.Position + Vector3.up) < 1.0f)
                    {
                        c.TakeDamage(26f, transform.position, 6f);
                        BurstPool.Burst(transform.position, Color.cyan, 14);
                        Destroy(gameObject);
                        return;
                    }
                }
            }
        }
    }
}
