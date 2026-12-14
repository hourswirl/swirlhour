/// Pantry cosmetics (docs/GDD.md §8).
enum PantryCategory { tips, stands, sprinkles, awnings }

class PantryItem {
  const PantryItem(this.id, this.name, this.category, this.price);
  final String id;
  final String name;
  final PantryCategory category;

  /// Price in tips; 0 = owned from the start.
  final int price;
}

const List<PantryItem> pantryItems = [
  PantryItem('tip_round', 'Round Tip', PantryCategory.tips, 0),
  PantryItem('tip_star', 'Star Tip', PantryCategory.tips, 60),
  PantryItem('tip_petal', 'Petal Tip', PantryCategory.tips, 120),
  PantryItem('tip_ruffle', 'Ruffle Tip', PantryCategory.tips, 180),
  PantryItem('tip_basket', 'Basket Weave', PantryCategory.tips, 260),
  PantryItem('tip_leaf', 'Leaf Tip', PantryCategory.tips, 340),
  PantryItem('stand_plate', 'Plain Plate', PantryCategory.stands, 0),
  PantryItem('stand_glass', 'Glass Dome Stand', PantryCategory.stands, 80),
  PantryItem('stand_tiered', 'Tiered Wire Stand', PantryCategory.stands, 150),
  PantryItem('stand_gilded', 'Gilded Pedestal', PantryCategory.stands, 280),
  PantryItem('spr_hundreds', 'Hundreds & Thousands', PantryCategory.sprinkles, 0),
  PantryItem('spr_stars', 'Sugar Stars', PantryCategory.sprinkles, 70),
  PantryItem('spr_hearts', 'Candy Hearts', PantryCategory.sprinkles, 130),
  PantryItem('spr_pearls', 'Sugar Pearls', PantryCategory.sprinkles, 220),
  PantryItem('awn_pink', 'Pink Stripe', PantryCategory.awnings, 0),
  PantryItem('awn_mint', 'Mint Stripe', PantryCategory.awnings, 50),
  PantryItem('awn_cocoa', 'Cocoa Scallop', PantryCategory.awnings, 110),
  PantryItem('awn_lemon', 'Lemon Gingham', PantryCategory.awnings, 200),
];

PantryItem pantryItem(String id) => pantryItems.firstWhere((i) => i.id == id);

/// Default (free) item per category.
const Map<PantryCategory, String> pantryDefaults = {
  PantryCategory.tips: 'tip_round',
  PantryCategory.stands: 'stand_plate',
  PantryCategory.sprinkles: 'spr_hundreds',
  PantryCategory.awnings: 'awn_pink',
};

const Map<PantryCategory, String> pantryTabNames = {
  PantryCategory.tips: 'Piping Tips',
  PantryCategory.stands: 'Cake Stands',
  PantryCategory.sprinkles: 'Sprinkles',
  PantryCategory.awnings: 'Awnings',
};
