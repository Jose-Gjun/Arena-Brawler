using ArenaBrawler.Audio;
using ArenaBrawler.Core;
using UnityEngine;

namespace ArenaBrawler.Player
{
    // WASD + mouse aim. Combo / dash / parry / Q vacuum / RMB cleave.
    // All verbs go through 120ms input buffers: no eaten clicks.
    public sealed class PlayerController : MonoBehaviour
    {
        public float MoveSpeed = 6.2f;
        public float DashSpeed = 17f;
        public float DashTime = 0.16f;
        public float DashCooldown = 0.85f;
        public float ParryWindow = 0.28f;
        public float ParryCooldown = 0.7f;
        public float QCooldown = 4f;
        public float QRange = 5.5f;
        public float CleaveCooldown = 1.6f;
        public float ArenaHalfExtent = 10.5f;

        private Health _health;
        private Transform _body, _weaponPivot, _shieldArc;
        private readonly InputBuffer _attackBuf = new InputBuffer();
        private readonly InputBuffer _dashBuf = new InputBuffer();
        private readonly InputBuffer _parryBuf = new InputBuffer();
        private readonly InputBuffer _qBuf = new InputBuffer();
        private readonly InputBuffer _cleaveBuf = new InputBuffer();

        private Vector3 _velocity;
        private Vector3 _aimDir = Vector3.forward;
        private int _comboIndex;
        private float _swingT = -1f;       // >=0 while swinging
        private bool _swingHitDone;
        private float _dashT, _dashCd, _parryT, _parryCd, _qCd, _cleaveCd;
        private float _cleaveWindupT = -1f;
        private float _vacuumT;
        private GameObject _arcFlash;

        public bool Parrying { get { return _parryT > 0f; } }
        public bool Dashing { get { return _dashT > 0f; } }
        public Vector3 AimDir { get { return _aimDir; } }

        private void Awake()
        {
            _health = GetComponent<Health>();
            _body = transform.Find("Body");
            _weaponPivot = transform.Find("WeaponPivot");
            _arcFlash = Telegraph.Sector(2.6f, 80f, new Color(0.6f, 0.95f, 1f, 0.35f));
            _shieldArc = Telegraph.Sector(1.4f, 55f, new Color(0.4f, 0.8f, 1f, 0.6f)).transform;
            _shieldArc.SetParent(transform, false);
            _shieldArc.localPosition = new Vector3(0f, 0.9f, 0f);
            _health.OnDamaged += (h, amt) =>
            {
                SynthAudio.Play("hurt");
                BurstPool.Burst(transform.position + Vector3.up, Color.red, 14);
            };
            _health.OnDied += h =>
            {
                GameState.PlayerDead = true;
                GameState.DeathAt = Time.realtimeSinceStartup;
                SynthAudio.Play("death");
            };
        }

        private void Update()
        {
            if (GameState.Paused || GameState.Loading || !_health.Alive) return;
            float now = Time.time;
            float dt = Time.deltaTime;

            // --- capture inputs into buffers (early / during dash / during recovery all kept)
            if (Input.GetMouseButtonDown(0)) _attackBuf.Press(now);
            if (Input.GetMouseButtonDown(1)) _cleaveBuf.Press(now);
            if (Input.GetKeyDown(KeyCode.Space)) _dashBuf.Press(now);
            if (Input.GetKeyDown(KeyCode.E)) _parryBuf.Press(now);
            if (Input.GetKeyDown(KeyCode.Q)) _qBuf.Press(now);

            _dashCd = Mathf.Max(0f, _dashCd - dt);
            _parryCd = Mathf.Max(0f, _parryCd - dt);
            _qCd = Mathf.Max(0f, _qCd - dt);
            _cleaveCd = Mathf.Max(0f, _cleaveCd - dt);
            _parryT = Mathf.Max(0f, _parryT - dt);
            if (_shieldArc != null) _shieldArc.gameObject.SetActive(Parrying);

            UpdateAim();

            // --- dash: cancels recovery + cleave windup, i-frames, buffered attack fires after
            if (_dashBuf.Peek(now) && _dashCd <= 0f && _dashT <= 0f)
            {
                _dashBuf.Consume(now);
                _dashT = DashTime; { var fa = GetComponent<FighterAnim>(); if (fa != null) fa.Play("Dodge", DashTime + 0.1f); }
                _dashCd = DashCooldown;
                _swingT = -1f;              // dash-cancel recovery
                _cleaveWindupT = -1f;
                _health.GrantInvuln(DashTime + 0.05f);
                Vector3 move = ReadMove();
                _velocity = (move.sqrMagnitude > 0.01f ? move.normalized : _aimDir) * DashSpeed;
                SynthAudio.Play("dash");
                BurstPool.Burst(transform.position + Vector3.up * 0.5f,
                    new Color(0.5f, 0.9f, 1f), 10, 2f);
            }

            if (_dashT > 0f)
            {
                _dashT -= dt;
                Move(_velocity * dt);
                if (_dashT <= 0f) _velocity = Vector3.zero;
                return; // attack buffer survives the dash and fires next frame
            }

            // --- parry (directional shield arc, reflect handled by Projectile)
            if (_parryBuf.Peek(now) && _parryCd <= 0f && _swingT < 0f)
            {
                _parryBuf.Consume(now);
                _parryT = ParryWindow; { var fa = GetComponent<FighterAnim>(); if (fa != null) fa.Play("Block", ParryWindow); }
                _parryCd = ParryCooldown;
                SynthAudio.Play("parryReady");
            }

            // --- Q vacuum: rooted, spiral pull, stagger. Distinct from dash.
            if (_qBuf.Peek(now) && _qCd <= 0f && _swingT < 0f)
            {
                _qBuf.Consume(now);
                _qCd = QCooldown;
                _vacuumT = 0.4f;
                SynthAudio.Play("vacuum");
                BurstPool.Burst(transform.position + Vector3.up, new Color(0.7f, 0.5f, 1f), 26, 3f);
            }
            if (_vacuumT > 0f)
            {
                _vacuumT -= dt;
                Vector3 gather = transform.position + _aimDir * 2.0f;
                foreach (var c in GameState.Combatants)
                {
                    if (c.Faction != Faction.Enemy || !c.Alive) continue;
                    float d = Vector3.Distance(c.Position, transform.position);
                    if (d <= QRange)
                    {
                        var mb = c as MonoBehaviour;
                        if (mb != null)
                            mb.transform.position = Vector3.MoveTowards(
                                mb.transform.position, gather, 11f * dt);
                    }
                }
                return; // rooted while vacuuming
            }

            // --- RMB heavy cleave: slow windup, wide arc, big knockback
            if (_cleaveWindupT >= 0f)
            {
                _cleaveWindupT -= dt;
                if (_weaponPivot != null)
                    _weaponPivot.localRotation = Quaternion.Euler(-70f, 0f, 0f);
                if (_cleaveWindupT <= 0f)
                {
                    DoArcHit(30f, 3.0f, 95f, 9f, ComboTable.CleaveHitstop, "swingHeavy");
                    _swingT = 0f; // reuse recovery gate below via combo index 2 timing tail
                    _comboIndex = 2;
                    _swingHitDone = true;
                    _swingT = ComboTable.Swings[2].Windup + ComboTable.Swings[2].Active;
                }
                return;
            }
            if (_cleaveBuf.Peek(now) && _cleaveCd <= 0f && _swingT < 0f)
            {
                _cleaveBuf.Consume(now);
                _cleaveCd = CleaveCooldown;
                _cleaveWindupT = 0.22f;
                return;
            }

            // --- combo swings from data table
            if (_swingT >= 0f)
            {
                var s = ComboTable.Swings[_comboIndex];
                float prev = _swingT;
                _swingT += dt;
                // lunge during windup+active
                if (_swingT < s.Windup + s.Active)
                    Move(_aimDir * s.Lunge * dt);
                // active window: hit once, exact sector
                if (!_swingHitDone && prev < s.Windup + s.Active && _swingT >= s.Windup)
                {
                    _swingHitDone = true;
                    DoArcHit(s.Damage, s.Range, s.HalfAngleDeg, 4f,
                        ComboTable.Hitstop[_comboIndex],
                        _comboIndex == 2 ? "swingHeavy" : "swing");
                }
                if (_weaponPivot != null)
                {
                    float k = Mathf.Clamp01(_swingT / s.Total);
                    _weaponPivot.localRotation = Quaternion.Euler(0f, Mathf.Lerp(-80f, 80f, k), 0f);
                }
                if (_swingT >= s.Total)
                {
                    _swingT = -1f;
                    _comboIndex = (_comboIndex + 1) % ComboTable.Swings.Length;
                    // buffered next swing chains immediately (no eaten click)
                    if (_attackBuf.Consume(now)) StartSwing();
                    else _comboIndex = 0;
                }
                return;
            }

            if (_attackBuf.Consume(now)) { StartSwing(); return; }

            // --- free movement
            Vector3 moveInput = ReadMove();
            Move(moveInput * MoveSpeed * dt);
            if (_body != null && moveInput.sqrMagnitude > 0.01f)
                _body.localPosition = new Vector3(0f, Mathf.Abs(Mathf.Sin(Time.time * 10f)) * 0.08f, 0f);
            FaceAim();
        }

        private void StartSwing()
        {
            var fa = GetComponent<FighterAnim>(); if (fa != null) fa.Play(_comboIndex == 1 ? "Attack2" : "Attack", 0.4f);
            _swingT = 0f;
            _swingHitDone = false;
            FaceAim();
        }

        private void DoArcHit(float damage, float range, float halfAngle, float knockback,
            float hitstop, string cue)
        {
            SynthAudio.Play(cue);
            _arcFlash.transform.position = transform.position + Vector3.up * 0.15f;
            _arcFlash.transform.rotation = Quaternion.LookRotation(_aimDir);
            _arcFlash.transform.localScale = Vector3.one * (range / 2.6f);
            _arcFlash.SetActive(true);
            StartCoroutine(HideArc());
            bool anyHit = false;
            foreach (var c in GameState.Combatants)
            {
                if (c.Faction != Faction.Enemy || !c.Alive) continue;
                if (ArenaMath.InSector(c.Position.x, c.Position.z,
                        transform.position.x, transform.position.z,
                        _aimDir.x, _aimDir.z, range, halfAngle))
                {
                    c.TakeDamage(damage, transform.position, knockback);
                    var mb = c as MonoBehaviour;
                    if (mb != null)
                        mb.transform.position += _aimDir * (knockback * 0.06f);
                    BurstPool.Burst(c.Position + Vector3.up, new Color(1f, 0.85f, 0.4f), 12);
                    anyHit = true;
                }
            }
            if (anyHit)
            {
                SynthAudio.Play("hit");
                HitStop.Kick(hitstop);
            }
        }

        private System.Collections.IEnumerator HideArc()
        {
            yield return new WaitForSeconds(0.12f);
            if (_arcFlash != null) _arcFlash.SetActive(false);
        }

        public void OnParrySuccess()
        {
            SynthAudio.Play("parry");
            HitStop.Kick(ComboTable.ParryHitstop);
            _health.Heal(4f);
            BurstPool.Burst(transform.position + Vector3.up * 1.2f, Color.cyan, 18);
        }

        private Vector3 ReadMove()
        {
            // Camera is fixed iso: screen up = world -Z+... use camera basis flattened.
            var cam = Camera.main;
            Vector3 fwd = cam != null ? cam.transform.forward : Vector3.forward;
            Vector3 right = cam != null ? cam.transform.right : Vector3.right;
            fwd.y = 0f; right.y = 0f;
            fwd.Normalize(); right.Normalize();
            Vector3 m = Vector3.zero;
            if (Input.GetKey(KeyCode.W)) m += fwd;
            if (Input.GetKey(KeyCode.S)) m -= fwd;
            if (Input.GetKey(KeyCode.D)) m += right;
            if (Input.GetKey(KeyCode.A)) m -= right;
            return m.sqrMagnitude > 1f ? m.normalized : m;
        }

        private void UpdateAim()
        {
            var cam = Camera.main;
            if (cam == null) return;
            Ray ray = cam.ScreenPointToRay(Input.mousePosition);
            var plane = new Plane(Vector3.up, Vector3.zero);
            float enter;
            if (plane.Raycast(ray, out enter))
            {
                Vector3 hit = ray.GetPoint(enter);
                Vector3 d = hit - transform.position;
                d.y = 0f;
                if (d.sqrMagnitude > 0.04f) _aimDir = d.normalized;
            }
            FaceAim();
        }

        private void FaceAim()
        {
            transform.rotation = Quaternion.LookRotation(_aimDir);
        }

        private void Move(Vector3 delta)
        {
            Vector3 p = transform.position + delta;
            p.x = Mathf.Clamp(p.x, -ArenaHalfExtent, ArenaHalfExtent);
            p.z = Mathf.Clamp(p.z, -ArenaHalfExtent, ArenaHalfExtent);
            p.y = 0f;
            transform.position = p;
        }
    }
}
