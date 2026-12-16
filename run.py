"""Run one invariant per TLC invocation and compare to the reference."""
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

jar = Path(os.environ['TLA_JAR']).resolve()
digest = 'b6cd3c359d6b9f5ee8af6699fb8e0e87606cbbff644954fbe79fd8f4b68da6f7'
if hashlib.sha256(jar.read_bytes()).hexdigest() != digest:
    sys.exit('Unexpected tla2tools.jar SHA-256')

out = Path('out')
out.mkdir(exist_ok=True)
header, *cases = Path('cases.tsv').read_text().splitlines()
reference = Path('results.tsv').read_text().splitlines()
if len(set(cases)) != len(cases) or len(reference) != len(cases)+1:
    sys.exit('Duplicate case or reference length mismatch')
count = 0
with (out/'actual.tsv').open('w') as actual:
    print(header+'\tdistinct\texit', file=actual)
    for idx, line in enumerate(cases, 1):
        module, fault, prop, kind, params = line.split('\t')
        if sys.argv[1:] and module not in sys.argv[1:]:
            continue
        stem = f'{idx:03}-{module}-{prop}'
        cfg, log = out/(stem+'.cfg'), out/(stem+'.log')
        init, step = ('Begin','Run') if module=='Wallet' else ('Init','Next')
        constants = '' if params=='-' else params.replace(' ', '\n  ')
        cfg.write_text(f'INIT {init}\nNEXT {step}\nCONSTANTS\n  Null = Null\n'
                       f'  Fault = "{fault}"\n  {constants}\nINVARIANT {prop}\n')
        with tempfile.TemporaryDirectory(prefix='core-q-') as tmp, log.open('w') as stream:
            cmd = ['java','-XX:+UseParallelGC','-Xmx1800m','-XX:ActiveProcessorCount=3',
                   '-Djava.io.tmpdir='+tmp,'-cp',str(jar),'tlc2.TLC','-workers','1','-fp','0',
                   '-seed','1','-noGenerateSpecTE','-metadir',tmp+'/states','-config',str(cfg),module]
            rc = subprocess.run(cmd, stdout=stream, stderr=subprocess.STDOUT).returncode
        t = log.read_text()
        states = '-'
        if kind == 'check':
            match = re.search(r'([\d,]+) distinct states found, 0 states left',t)
            ok = rc == 0 and 'No error has been found' in t and match
            if ok:
                states = match[1].replace(',', '')
        else:
            ok = kind in ('mutant','witness') and rc == 12 and f'Invariant {prop} is violated' in t
        if not ok:
            sys.exit(f'{log}: unexpected result\n{t[-1300:]}')
        result = f'{line}\t{states}\t{rc}'
        print(result, file=actual, flush=True)
        print(stem, kind, states, flush=True)
        if reference[idx] != result:
            sys.exit(f'{log}: reference mismatch: {result}')
        count += 1
if not count:
    sys.exit('No matching modules')
print(f'{count} configurations matched')
