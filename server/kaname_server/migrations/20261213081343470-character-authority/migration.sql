BEGIN;

--
-- ACTION ALTER TABLE
--
ALTER TABLE "esi_identity" ADD COLUMN IF NOT EXISTS "authorityRevision" bigint NOT NULL DEFAULT 0;

-- A completed handover already parked the server credential. Its old
-- consent cannot authorize the next Return, which requires fresh approval.
WITH cleared AS (
    DELETE FROM esi_scope_opt_in o
    USING esi_identity i, esi_holder_assignment h
    WHERE o."identityId" = i.id AND o."scopeClass" = 'characterSkills'
      AND h."characterId" = i."characterId" AND h.phase = 'deviceReserved'
    RETURNING o."identityId"
)
UPDATE esi_identity i SET "authorityRevision" = i."authorityRevision" + 1
FROM cleared WHERE i.id = cleared."identityId";

--
-- MIGRATION VERSION FOR kaname
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('kaname', '20261213081343470-character-authority', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20261213081343470-character-authority', "timestamp" = now();

--
-- MIGRATION VERSION FOR serverpod
--
INSERT INTO "serverpod_migrations" ("module", "version", "timestamp")
    VALUES ('serverpod', '20260824182259319', now())
    ON CONFLICT ("module")
    DO UPDATE SET "version" = '20260824182259319', "timestamp" = now();


COMMIT;
