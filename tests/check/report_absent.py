#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-or-later
"""Fail if $APAX_TEST_OUT/check/NAME.apax-report exists (check=off must write no report)."""
import os
import sys
from pathlib import Path

path = Path(os.environ.get("APAX_TEST_OUT", "build/tests")) / "check" / f"{sys.argv[1]}.apax-report"
sys.exit(f"{path.name} exists but check=off must not write it" if path.exists() else 0)
