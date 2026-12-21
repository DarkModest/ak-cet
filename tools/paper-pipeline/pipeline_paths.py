"""Shared repository-relative and environment-overridable paths for paper-pipeline."""

from __future__ import annotations

import os
from pathlib import Path
import shutil


REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_HTML_PATH = REPO_ROOT / "ak-cet4.html"
# Checked-in snapshot of the Bilibili part map; the corpus build reads this,
# never the 2 MB HTML web build (which can be replaced by a new web release).
DEFAULT_BILI_PARTS_PATH = REPO_ROOT / "tools" / "paper-pipeline" / "bili_parts.json"
DEFAULT_OUT_DIR = REPO_ROOT / "papers"


def resolve_env_path(env_var: str, fallback: Path) -> Path:
    """Return expanded Path from *env_var* when set and non-empty, else *fallback*."""
    raw = os.environ.get(env_var, "").strip()
    if raw:
        return Path(os.path.expandvars(os.path.expanduser(raw)))
    return fallback


DEFAULT_PAPERS_ROOT = resolve_env_path(
    "AK_CET_PAPERS_ROOT",
    REPO_ROOT / ".cache" / "cet4-papers" / "四级真题",
)
DEFAULT_CACHE_ROOT = resolve_env_path(
    "AK_CET_CACHE_ROOT",
    REPO_ROOT / ".cache" / "phase1_cache",
)
DEFAULT_SPARSE_ROOT = resolve_env_path(
    "AK_CET_SPARSE_ROOT",
    REPO_ROOT / ".cache" / "cet46-sparse" / "四级真题",
)


def resolve_default_soffice() -> Path:
    """Resolve LibreOffice ``soffice`` executable from env, PATH, or standard install dirs."""
    for env_var in ("AK_CET_SOFFICE", "SOFFICE_BIN"):
        raw = os.environ.get(env_var, "").strip()
        if raw:
            return Path(os.path.expandvars(os.path.expanduser(raw)))

    which_hit = shutil.which("soffice.COM") or shutil.which("soffice")
    if which_hit:
        return Path(which_hit)

    for prog_var in ("PROGRAMFILES", "PROGRAMFILES(X86)"):
        prog_dir = os.environ.get(prog_var, "").strip()
        if prog_dir:
            candidate = Path(prog_dir) / "LibreOffice" / "program" / "soffice.COM"
            if candidate.is_file():
                return candidate

    mac_candidate = Path("/Applications/LibreOffice.app/Contents/MacOS/soffice")
    if mac_candidate.is_file():
        return mac_candidate

    return Path("soffice")
