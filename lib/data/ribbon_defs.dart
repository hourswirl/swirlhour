/// The 24 ribbons (docs/GDD.md §9). The judge is `judgeRibbons` in
/// ribbon_judge.dart; ProgressStore runs it after every record and buy.
class RibbonDef {
  const RibbonDef(this.id, this.name, this.description, this.colour);
  final String id;
  final String name;
  final String description;

  /// Ribbon image: pink, mint, gold or cocoa (`assets/art/ribbon_<colour>.png`).
  final String colour;
}

const List<RibbonDef> ribbonDefs = [
  RibbonDef('first_slice', 'First Slice', 'Serve any order', 'pink'),
  RibbonDef('neat_hand', 'Neat Hand', 'Earn 3 swirls on any order', 'pink'),
  RibbonDef('book1', 'Birthday Baker', 'Serve every order in Birthday Counter', 'mint'),
  RibbonDef('book2', 'Wedding Planner', 'Serve every order in Wedding Tiers', 'mint'),
  RibbonDef('book3', 'Carnival Cook', 'Serve every order in Carnival Stall', 'mint'),
  RibbonDef('book4', 'Grand Finalist', 'Serve every order in Grand Bake Show', 'mint'),
  RibbonDef('all3_book1', 'Perfect Party', '3 swirls on every Birthday Counter order', 'gold'),
  RibbonDef('all3_all', 'Master Piper', '3 swirls on all 46 orders', 'gold'),
  RibbonDef('sugar1', 'Sugar Rush!', 'Trigger a Sugar Rush', 'pink'),
  RibbonDef('sugar3', 'Sugar Spree', 'Trigger 3 Sugar Rushes in one order or Special cake', 'gold'),
  RibbonDef('flow30', 'Steady Flow', 'Reach Flow ×30', 'pink'),
  RibbonDef('flawless', 'Flawless Finish', 'Finish an order or Special cake with every mark Neat and no smudges', 'gold'),
  RibbonDef('cherry10', 'Cherry Picker', 'Pipe 10 golden cherries Neat', 'cocoa'),
  RibbonDef('cherry50', 'Orchard of Cherries', 'Pipe 50 golden cherries Neat', 'gold'),
  RibbonDef('rush10', 'Brunch Crowd', 'Serve 10 cakes in one Lunch Rush', 'cocoa'),
  RibbonDef('rush25', 'Teatime Crowd', 'Serve 25 cakes in one Lunch Rush', 'cocoa'),
  RibbonDef('rush40', 'Midnight Crowd', 'Serve 40 cakes in one Lunch Rush', 'gold'),
  RibbonDef('special1', 'Daily Bread', "Serve a Today's Special", 'mint'),
  RibbonDef('streak3', 'Three Candles', 'Reach a 3-day candle streak', 'cocoa'),
  RibbonDef('streak7', 'A Week of Candles', 'Reach a 7-day candle streak', 'gold'),
  RibbonDef('window12', 'Window Dresser', 'Have 12 cakes in the window', 'mint'),
  RibbonDef('shop3', 'Pantry Regular', 'Buy 3 Pantry items', 'cocoa'),
  RibbonDef('shop_all', 'Fully Stocked', 'Own every Pantry item', 'gold'),
  RibbonDef('cakes100', 'Hundred Cakes', 'Serve 100 cakes in total', 'gold'),
];

RibbonDef ribbonDef(String id) => ribbonDefs.firstWhere((r) => r.id == id);
