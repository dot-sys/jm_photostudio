-- needs vorp_inventory's own `items` table (run its SQL first)
INSERT INTO `items` (`item`, `label`, `limit`, `can_remove`, `type`, `usable`, `desc`, `weight`)
VALUES ('jm_photo', 'Lichtbild', 50, 1, 'item_standard', 1, 'Ein Lichtbild aus dem Photoatelier.', 0.01)
ON DUPLICATE KEY UPDATE `label` = 'Lichtbild', `usable` = 1, `weight` = 0.01;
