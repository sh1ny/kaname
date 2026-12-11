BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "esi_session" ADD COLUMN "ref" text;
CREATE UNIQUE INDEX "esi_session_ref_idx" ON "esi_session" USING btree ("ref");

--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261209164801428-session-ref', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261209164801428-session-ref', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;
