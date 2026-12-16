"""Print the paper's counts without mistaking repeated searches for new settings."""
import csv
from pathlib import Path

with Path(__file__).with_name('results.tsv').open() as stream:
    rows = list(csv.DictReader(stream, delimiter='\t'))

print('module sets checks mutants witnesses mutated_settings states_per_setting states_per_run')
for name in sorted({r['module'] for r in rows}) + ['Total']:
    group = [r for r in rows if name == 'Total' or r['module'] == name]
    settings = {}
    mutants = set()
    visits = 0
    for row in group:
        key = row['module'], row['fault'], row['constants']
        if row['kind'] == 'check':
            n = int(row['distinct'])
            if settings.setdefault(key, n) != n:
                raise ValueError(f'Inconsistent graph size for {key}')
            visits += n
        elif row['kind'] == 'mutant':
            mutants.add(key)
    print(name, len(settings), *(sum(r['kind'] == k for r in group)
          for k in ('check', 'mutant', 'witness')), len(mutants),
          sum(settings.values()), visits)
