import com.servpp.service.transaction.JdbcQuantumJournalStore;

import com.servpp.calc.CalcBudget;
import com.servpp.service.ngr.EmittedBlock;
import com.servpp.service.ngr.QuantumCall;
import com.servpp.service.ngr.QuantumStores;
import java.math.BigDecimal;
import java.util.List;

// Standalone probe of the public staging API, using in-memory H2.
public final class MixedAlias {
    static final class Wallet {
        BigDecimal cash;
        Wallet(int initial) { cash = BigDecimal.valueOf(initial); }
    }

    public static void main(String[] args) throws Exception {
        var ds = new org.h2.jdbcx.JdbcDataSource();
        ds.setURL("jdbc:h2:mem:mixed;DB_CLOSE_DELAY=-1");
        var store = new JdbcQuantumJournalStore(ds);
        var stores = new QuantumStores();
        stores.setQuantumJournalStore(store);
        var a = new Wallet(10);
        var b = new Wallet(0);
        QuantumStores.with(stores, () -> EmittedBlock.quantumOnly(new Object[]{a,b}, "move", tx -> {
            var q = QuantumCall.open(tx).aggregate();
            for (var w : List.of(a,b)) {
                q.add("move", "Wallet.cash", w == a ? "A" : "B", w, "cash",
                      () -> w.cash, x -> w.cash = x, false, false, false);
            }
            q.lockPositions();
            var x = q.position(a, "cash");
            var y = q.position(b, "cash");
            var budget = new CalcBudget(100, 10);
            q.stageLeg(budget, new BigDecimal("0.1"), x, 10, 0, x, 10, 0);
            q.stageLeg(budget, BigDecimal.ONE, x, 10, 0, y, 10, 0);
            q.applyStaged();
            q.bookPositions();
            q.conserve();
        }));
        if (a.cash.intValueExact()!=9 || b.cash.intValueExact()!=1 || store.findAll().size()!=2)
            throw new IllegalStateException("unexpected aggregate result");
        System.out.println("Mixed alias skipped, distinct payment applied once");
    }
}
