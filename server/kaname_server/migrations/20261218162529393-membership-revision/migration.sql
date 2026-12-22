BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "esi_identity" ADD COLUMN "membershipRevision" bigint NOT NULL DEFAULT 0;

--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261218162529393-membership-revision', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261218162529393-membership-revision', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20261016112037532', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261016112037532', "timestamp" = now();


COMMIT;
