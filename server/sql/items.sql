-- needs vorp_inventory's own `items` table (run its SQL first)
INSERT INTO `items` (`item`, `label`, `limit`, `can_remove`, `type`, `usable`, `desc`)
VALUES ('jm_photo', 'Lichtbild', 50, 1, 'item_standard', 1, 'Ein Lichtbild aus dem Photoatelier.')
ON DUPLICATE KEY UPDATE `label` = 'Lichtbild', `usable` = 1;
