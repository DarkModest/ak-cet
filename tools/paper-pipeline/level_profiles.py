"""Single source of per-level paper-pipeline rules.

The Dart domain layer keeps the same numbers in
``packages/cet4_core/lib/src/model/exam_profile.dart``.  Anything the Python
side needs to tell CET-4 from CET-6 lives here so the validator, the CET-6
builder, and the migration script cannot drift apart; ``test_level_profiles.py``
parses the Dart profile and fails when the two copies disagree.

Only values that actually differ between levels belong here.  Reading layout,
score arithmetic, and the shared section names are identical for both levels
and stay in the callers.
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class LevelProfile:
    """One exam level's pipeline-relevant rules."""

    level: str
    id_prefix: str
    session_min: str
    session_max: str
    max_zip_bytes: int
    listening_minutes: int
    listening_sections: tuple[tuple[str, int, int], ...]
    writing_words: tuple[int, int]
    translation_chars: tuple[int, int]
    listening_q_range: tuple[int, int] = (1, 26)
    required_meta: tuple[str, ...] = ()
    level_meta_key: str | None = None

    @property
    def max_zip_mb(self) -> float:
        return self.max_zip_bytes / (1024 * 1024)


# CET-4 keeps the values the shipped corpus was built and validated against:
# 2016.06-2026.06 and a 0.7 MB bundle ceiling.
CET4_PROFILE = LevelProfile(
    level="cet4",
    id_prefix="",
    session_min="2016.06",
    session_max="2026.06",
    max_zip_bytes=int(0.7 * 1024 * 1024),
    listening_minutes=25,
    listening_sections=(
        ("LISTENING:Section A", 1, 7),
        ("LISTENING:Section B", 8, 15),
        ("LISTENING:Section C", 16, 25),
    ),
    writing_words=(120, 180),
    translation_chars=(140, 160),
)

# CET-6 starts at 2015.06 (the oldest set the upstream source has) and its 68
# papers compress past the CET-4 0.7 MB ceiling, so give it 1.5 MB — enough
# headroom for the measured ~0.75 MB while still catching a runaway bundle.
CET6_PROFILE = LevelProfile(
    level="cet6",
    id_prefix="cet6_",
    session_min="2015.06",
    session_max="2026.06",
    max_zip_bytes=int(1.5 * 1024 * 1024),
    listening_minutes=30,
    listening_sections=(
        ("LISTENING:Section A", 1, 8),
        ("LISTENING:Section B", 9, 15),
        ("LISTENING:Section C", 16, 25),
    ),
    writing_words=(150, 200),
    translation_chars=(180, 200),
    required_meta=("level",),
    level_meta_key="level",
)

EXAM_PROFILES: dict[str, LevelProfile] = {
    "cet4": CET4_PROFILE,
    "cet6": CET6_PROFILE,
}


def profile_for(level: str | None) -> LevelProfile:
    """Return the profile for ``level``, defaulting to CET-4."""
    return EXAM_PROFILES.get((level or "").strip().lower(), CET4_PROFILE)


def level_of(entry: dict[str, object] | None) -> str:
    """The level an index entry declares, defaulting to CET-4."""
    raw = str((entry or {}).get("level") or "").strip().lower()
    return raw if raw in EXAM_PROFILES else "cet4"


def prefixed_id(raw_id: str, level: str) -> str:
    """Give ``raw_id`` the level's id prefix exactly once."""
    prefix = profile_for(level).id_prefix
    return raw_id if not prefix or raw_id.startswith(prefix) else prefix + raw_id
