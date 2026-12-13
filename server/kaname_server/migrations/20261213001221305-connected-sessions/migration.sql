BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "esi_session" ADD COLUMN "entryKey" uuid NOT NULL DEFAULT gen_random_uuid();
ALTER TABLE "esi_session" ADD COLUMN "client" text;
ALTER TABLE "esi_session" ADD COLUMN "system" text;
ALTER TABLE "esi_session" ADD COLUMN "lastUsedAt" timestamp without time zone;
CREATE UNIQUE INDEX "esi_session_entry_idx" ON "esi_session" USING btree ("entryKey");
CREATE INDEX "esi_session_page_idx" ON "esi_session" USING btree ("accountId", "lastUsedAt", "entryKey");

--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261213001221305-connected-sessions', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261213001221305-connected-sessions', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;
