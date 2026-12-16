"""Verify a fresh test run and run the extra probe on the same dependencies."""
from pathlib import Path
import sys
import subprocess
import xml.etree.ElementTree as ET

reports = Path(sys.argv[1]) / 'appframe/target/surefire-reports'
expected = {'QuantumStoreTransferTest':19, 'JournalQuantumSettlementTest':25,
            'QuantumDeltaReversalTest':1, 'SettlementQuantumAccessAdapterTest':22}
for name, count in expected.items():
    fq = 'com.servpp.service.transaction.'+name
    root = ET.parse(reports / ('TEST-'+fq+'.xml')).getroot()
    if (root.get('name') != fq or int(root.get('tests')) != count or
        len(root.findall('testcase')) != count or any(int(root.get(k)) for k in ('errors','failures','skipped'))):
        sys.exit('Unexpected test results for '+fq)
    print(name, count, flush=True)
    if name=='QuantumStoreTransferTest':
        cp = root.find("./properties/property[@name='java.class.path']").get('value')
subprocess.run(['java','-cp',cp,str(Path(__file__).with_name('MixedAlias.java'))],check=True)
