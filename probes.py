"""Synthetic compiler inputs only. Usage: python3 probes.py /path/to/spp-basic-cli.jar"""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess,sys
model="""domain ledger;
Entity Account { String code; quantum long a; quantum long b; quantum long c; }
Contract Request short request { long amount; }
quantum update moveAB(Account, Request) {
    account.a -> account.b : request.amount;
}
quantum update moveBC(Account, Request) {
    account.b -> account.c : request.amount;
}
Scenario firstMove(Account, Request) {
    transaction { moveAB bounds { account.a: [0, null]; }; }
}
Scenario secondMove(Account, Request) {
    transaction { moveBC bounds { account.b: [0, null]; }; }
}
"""
app="""domain ledger;
application basicLedger { environment develop { deploy ledger;
    transactions { mode: LOCAL; resource: ledgerResource; } } }
tables entities { table ACCOUNT(Account) { primarykey(Account.code); } }
transactions { default at resource ledgerResource; }
scope { local { repository account where (code == account.code) using records findAccount; } }
"""
phy="""domain ledger;
phy { environment develop {
    repository records { adapter jdbcObjectRepository; config default = true; config appDdlTables = true;
        config datasourceUrl = "jdbc:h2:mem:l;DB_CLOSE_DELAY=-1"; config driverClassName = "org.h2.Driver"; config table = "records"; }
    backend ledgerDb { adapter localJdbc; at ledgerResource; repository records; quantumStore q;
        config datasourceUrl = "jdbc:h2:mem:l;DB_CLOSE_DELAY=-1"; config driverClassName = "org.h2.Driver"; }
    quantumStore q { adapter jdbcQuantum; config datasourceUrl = "jdbc:h2:mem:l;DB_CLOSE_DELAY=-1"; config driverClassName = "org.h2.Driver";
        config journalStore = "com.servpp.service.transaction.JdbcQuantumJournalStore"; config journalTable = "journal"; config valueTable = "vals"; }
} }
"""
explicit="""
    quantum resource(ledgerResource, Account.a, Account.b) moveAB;
    quantum resource(ledgerResource, Account.b, Account.c) moveBC;
"""
def check(name,src,config,diagnostic=None):
    with TemporaryDirectory(prefix="core-q-") as tmp:
        root=Path(tmp)
        for ext,body in [('spp',src),('app',config),('phy',phy)]:
            (root/('ledger.'+ext)).write_text(body)
        print(name,flush=True)
        result=subprocess.run(['java','-Djava.io.tmpdir='+tmp,'-jar',sys.argv[1],'check',
            '--source',tmp,'--environment','develop'],capture_output=True,text=True)
        output=result.stdout+result.stderr
        if name == "inferred" and "[warn] ledger: [SPP_APP_MIGRATION]" not in output:
            sys.exit("Expected the APP migration warning")
        if (diagnostic is None and result.returncode) or (diagnostic is not None and
                (not result.returncode or diagnostic not in output)):
            sys.exit(output)
        print(diagnostic or 'accepted')
check('inferred',model,app)
check('explicit',model,app.replace("scope { local {","scope { local {"+explicit),"multiple conserved attribute sets")
check('undeclared',model.replace('account.a: [0, null];','account.c: [0, null];'),app,'SPP_QUANTUM_BOUND_REQUIRED')
check('assignment',model.replace('account.a -> account.b :','account.a ='),app,'[P0-a]')
check('outside',model,app.replace('scope { local {','scope { local { quantum resource(ledgerResource, Account.a, Account.c) moveAB;'),"Both quantum transfer endpoints")
