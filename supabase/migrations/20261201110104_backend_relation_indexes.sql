-- Cover relation lookups, retained history and deletion checks by owner.
CREATE INDEX allocations_obligation_idx ON hisaab.allocations(owner_id, obligation_id);
CREATE INDEX budget_rules_category_idx ON hisaab.budget_rules(owner_id, category_id);
CREATE INDEX journal_account_idx ON hisaab.journal_entries(owner_id, account_id);
CREATE INDEX journal_counter_account_idx ON hisaab.journal_entries(owner_id, counter_account_id);
CREATE INDEX journal_category_idx ON hisaab.journal_entries(owner_id, category_id);
CREATE INDEX journal_person_idx ON hisaab.journal_entries(owner_id, person_id);
CREATE INDEX obligations_person_idx ON hisaab.obligations(owner_id, person_id);
CREATE INDEX obligations_category_idx ON hisaab.obligations(owner_id, default_category_id);

-- Removed the historical standalone-login mapping. Hosted identity is only
-- verified auth.uid() plus a live matching session; this table is unused/empty.
DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM hisaab.local_identities) THEN
        RAISE EXCEPTION 'legacy_identity_mapping_requires_review';
    END IF;
END $$;
DROP TABLE hisaab.local_identities;
