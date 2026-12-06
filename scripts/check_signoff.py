"""Check the nine extracted TT corners and physical metrics in a GDS artifact."""
import csv
from decimal import Decimal
from pathlib import Path
import sys


def check(path):
    with path.open(newline="") as source:
        metrics = dict(csv.reader(source))
    failures = []
    for rc in ("min", "nom", "max"):
        for pvt in ("ff_n40C_1v95", "tt_025C_1v80", "ss_100C_1v60"):
            corner = f"{rc}_{pvt}"
            def value(key):
                return Decimal(metrics[f"{key}__corner:{corner}"])
            slew = value("design__max_slew_violation__count")
            cap = value("design__max_cap_violation__count")
            setup, hold = value("timing__setup__ws"), value("timing__hold__ws")
            setup_tns, hold_tns = value("timing__setup__tns"), value("timing__hold__tns")
            print(f"{corner}: slew={slew} cap={cap} setup={setup} ns hold={hold} ns")
            if any((slew, cap, setup_tns, hold_tns)) or setup < 0 or hold <= Decimal("0.05"):
                failures.append(corner)
    for key in ("route__drc_errors", "magic__drc_error__count", "design__lvs_error__count",
                "antenna__violating__nets", "antenna__violating__pins"):
        if Decimal(metrics[key]) != 0:
            failures.append(f"{key}={metrics[key]}")
    if failures:
        raise SystemExit("Electrical or physical signoff failed: " + ", ".join(failures))
    print("PASS all nine corners and physical metrics")


if __name__ == "__main__":
    check(Path(sys.argv[1]))
