/**
 * Color ideas for the bundled pages (spec/svg-profile-v1.md §13.1): one
 * suggested color per region and an optional page background. The generators
 * write them into each manifest. Colors come from the apps' crayon palette so
 * a child can always find the suggested crayon.
 */

/** The apps' crayons (ios/Colorino/Palette.swift). */
export const CRAYON = {
  red: '#E63946',
  pink: '#FF8FB1',
  orange: '#FF8A3D',
  peach: '#FFBFA8',
  yellow: '#FFD93D',
  lightYellow: '#FFF1A8',
  lightGreen: '#9BD770',
  green: '#3FA34D',
  mint: '#A8E6CF',
  teal: '#1F9D8A',
  sky: '#A9DDF5',
  blue: '#2C7FD6',
  darkBlue: '#27408B',
  lavender: '#B9A7F5',
  purple: '#6A4FE0',
  magenta: '#C04BC0',
  skin1: '#FDE7D6',
  skin2: '#F5CBA7',
  skin3: '#E0A57A',
  skin4: '#C68642',
  skin5: '#8D5524',
  skin6: '#5A3A22',
  brown: '#8B5A2B',
  grey: '#9E9E9E',
  black: '#2B2B2B',
  white: '#FFFFFF',
} as const;

export interface ColorIdeas {
  background?: string;
  regions: Record<string, string>;
}

const c = CRAYON;

export const COLOR_IDEAS: Record<string, ColorIdeas> = {
  // Animal friends
  cat_001: {
    background: c.lightYellow,
    regions: { cushion: c.lavender, tail: c.orange, body: c.orange, belly: c.peach, paws: c.peach, ears: c.orange, inner_ears: c.pink, head: c.orange, eyes: c.white, nose: c.pink },
  },
  dinosaur_001: {
    background: c.sky,
    regions: { tail: c.lightGreen, body: c.lightGreen, belly: c.lightYellow, spots: c.teal, feet: c.green, head: c.lightGreen, eyes: c.white },
  },
  fish_001: {
    background: c.sky,
    regions: { sand: c.lightYellow, seaweed: c.green, bubbles: c.white, tail: c.orange, fins: c.orange, body: c.yellow, stripes: c.orange, eye: c.white },
  },
  owl_001: {
    background: c.darkBlue,
    regions: { branch: c.brown, leaves: c.green, tufts: c.skin4, body: c.skin4, belly: c.skin2, wings: c.brown, eye_patches: c.lightYellow, eyes: c.white, beak: c.orange, feet: c.orange },
  },
  // Garden and sky
  flower_001: {
    background: c.lightYellow,
    regions: { stem: c.green, leaves: c.lightGreen, pot: c.skin4, pot_rim: c.brown, petals_back: c.magenta, petals_front: c.pink, center: c.yellow },
  },
  sun_001: {
    regions: { rainbow_outer: c.red, rainbow_middle: c.yellow, rainbow_inner: c.blue, rays: c.orange, sun: c.yellow, cloud: c.white, hills: c.lightGreen },
    background: c.sky,
  },
  butterfly_001: {
    background: c.mint,
    regions: { lower_wings: c.purple, upper_wings: c.lavender, wing_spots: c.yellow, body: c.black, head: c.black },
  },
  tree_001: {
    background: c.sky,
    regions: { trunk: c.brown, leaves: c.green, apples: c.red, grass: c.lightGreen },
  },
  // Let's go
  car_001: {
    background: c.sky,
    regions: { road: c.grey, car_body: c.red, windows: c.sky, lights: c.yellow, wheels: c.black, hubcaps: c.grey },
  },
  rocket_001: {
    background: c.darkBlue,
    regions: { stars: c.lightYellow, planet: c.magenta, flame: c.orange, fins: c.red, body: c.white, nose: c.red, window_frame: c.grey, window: c.sky, stripe: c.blue },
  },
  boat_001: {
    background: c.sky,
    regions: { mast: c.brown, flag: c.red, big_sail: c.white, small_sail: c.lightYellow, hull: c.blue, waves: c.teal, sun: c.yellow },
  },
  house_001: {
    background: c.sky,
    regions: { smoke: c.grey, chimney: c.brown, walls: c.lightYellow, roof: c.red, roof_window: c.sky, door: c.brown, windows: c.sky, grass: c.lightGreen, path: c.skin3 },
  },
  // First shapes
  balloons_001: {
    background: c.sky,
    regions: { left_balloon: c.red, right_balloon: c.blue, middle_balloon: c.yellow, knots: c.orange, bow: c.pink, bow_knot: c.magenta },
  },
  star_001: {
    background: c.darkBlue,
    regions: { little_stars: c.lightYellow, cloud: c.white, star: c.yellow, cheeks: c.pink },
  },
  icecream_001: {
    background: c.mint,
    regions: { cone: c.skin3, bottom_scoop: c.pink, top_scoop: c.peach, sprinkles: c.blue, cherry: c.red },
  },
  // Geo zoo
  fox_001: {
    background: c.lightYellow,
    regions: { sun: c.yellow, hills: c.lightGreen, tail: c.orange, tail_tip: c.white, body: c.orange, chest: c.white, paws: c.brown, ears: c.orange, inner_ears: c.peach, head: c.orange, muzzle: c.white, eyes: c.white, nose: c.black },
  },
  penguin_001: {
    background: c.sky,
    regions: { snowflakes: c.white, icebergs: c.white, iceberg_shade: c.sky, sea: c.blue, ice_floe: c.white, feet: c.orange, wings: c.black, body: c.black, belly: c.white, face: c.white, scarf: c.red, scarf_stripes: c.yellow, eyes: c.white, cheeks: c.pink, beak: c.orange },
  },
  whale_001: {
    background: c.lightYellow,
    regions: { sun: c.yellow, clouds: c.white, spout: c.sky, drops: c.sky, waves_back: c.teal, tail: c.blue, body: c.blue, belly: c.sky, fin: c.darkBlue, eye: c.white, waves_middle: c.blue, waves_front: c.darkBlue },
  },
  bear_001: {
    background: c.sky,
    regions: { sun: c.yellow, mountains: c.lavender, snow: c.white, grass: c.lightGreen, ears: c.brown, inner_ears: c.skin3, body: c.brown, belly: c.skin3, legs: c.brown, foot_pads: c.skin3, heart: c.red, arms: c.brown, head: c.brown, muzzle: c.skin2, nose: c.black, cheeks: c.pink },
  },
  // Under the sea
  octopus_001: {
    background: c.sky,
    regions: { fish: c.yellow, sand: c.lightYellow, coral: c.peach, starfish: c.orange, bubbles: c.white, tentacles: c.magenta, head: c.magenta, spots: c.pink, eyes: c.white, cheeks: c.pink },
  },
  turtle_001: {
    background: c.sky,
    regions: { seagrass: c.green, fish: c.orange, bubbles: c.white, flippers: c.lightGreen, tail: c.lightGreen, head: c.lightGreen, shell: c.teal, middle_plate: c.mint, plates: c.green },
  },
  jellyfish_001: {
    background: c.sky,
    regions: { sand: c.lightYellow, rocks: c.grey, starfish: c.orange, fish: c.yellow, tentacles: c.lavender, frills: c.pink, bell: c.lavender, bell_pattern: c.purple, cheeks: c.pink },
  },
  submarine_001: {
    background: c.teal,
    regions: { sea_floor: c.lightYellow, rocks: c.grey, seaweed: c.green, fish: c.orange, bubbles: c.white, light: c.lightYellow, periscope: c.grey, tower: c.yellow, tail_fin: c.orange, propeller: c.grey, hull: c.yellow, stripe: c.red, rims: c.grey, windows: c.sky },
  },
  // Space explorers
  planet_001: {
    background: c.darkBlue,
    regions: { stars: c.lightYellow, moon: c.grey, craters: c.white, comet: c.yellow, ring_back: c.lightYellow, planet: c.orange, bands: c.red, ring_front: c.lightYellow },
  },
  ufo_001: {
    background: c.darkBlue,
    regions: { stars: c.lightYellow, beam: c.lightYellow, ground: c.lavender, craters: c.purple, dome: c.sky, antennas: c.grey, antenna_balls: c.red, alien: c.lightGreen, saucer: c.grey, saucer_band: c.purple, lights: c.yellow },
  },
  robot_001: {
    background: c.lightYellow,
    regions: { gears: c.grey, gear_middles: c.yellow, floor: c.lavender, antenna: c.grey, antenna_light: c.red, ears: c.blue, arms: c.sky, hands: c.grey, legs: c.sky, feet: c.blue, neck: c.grey, body: c.sky, panel: c.white, heart: c.red, buttons: c.yellow, head: c.sky, eyes: c.white, mouth: c.white },
  },
  moonbase_001: {
    background: c.darkBlue,
    regions: { stars: c.lightYellow, earth: c.blue, land: c.green, ground: c.grey, craters: c.white, base: c.white, base_windows: c.sky, flag_pole: c.grey, flag: c.red, flag_star: c.yellow, dish: c.white, cabin: c.orange, cabin_window: c.sky, rover: c.yellow, wheels: c.black, hubcaps: c.grey },
  },
  // Trace-the-dots pages (content/trace)
  trace_ball: { background: c.sky, regions: { piece_1: c.red, piece_2: c.yellow, piece_3: c.blue, piece_4: c.white } },
  trace_heart: { background: c.lightYellow, regions: { heart: c.red } },
  trace_fish: { background: c.sky, regions: { tail: c.orange, body: c.yellow, eye: c.white } },
  trace_house: { background: c.sky, regions: { walls: c.peach, roof: c.red, door: c.brown } },
  trace_sun: { background: c.sky, regions: { sun: c.yellow } },
  trace_apple: { background: c.lightYellow, regions: { apple: c.red, leaf: c.green } },
  trace_cloud: { background: c.blue, regions: { cloud: c.white } },
  trace_tree: { background: c.sky, regions: { trunk: c.brown, leaves: c.green } },
  trace_star: { background: c.darkBlue, regions: { star: c.yellow } },
  trace_kite: { background: c.sky, regions: { part_1: c.red, part_2: c.yellow, part_3: c.blue, part_4: c.green, bow_1: c.pink, bow_2: c.purple } },
  trace_boat: { background: c.sky, regions: { hull: c.orange, sail: c.white } },
  trace_house_numbers: { background: c.lightGreen, regions: { house: c.yellow, door: c.blue, window: c.sky } },
  trace_balloon: { background: c.sky, regions: { balloon: c.red, knot: c.red } },
  trace_ice_cream: { background: c.lightYellow, regions: { cone: c.brown, scoop: c.pink } },
  trace_flower: { background: c.lightGreen, regions: { stem: c.green, petals: c.pink, middle: c.yellow } },
  trace_car: { background: c.sky, regions: { body: c.red, wheel_1: c.black, wheel_2: c.black } },
  trace_cat: { background: c.mint, regions: { ears: c.orange, face: c.orange } },
  trace_snail: { background: c.lightGreen, regions: { body: c.lightYellow, shell: c.orange } },
  trace_mushroom: { background: c.lightGreen, regions: { stem: c.lightYellow, cap: c.red, spots: c.white } },
  trace_cupcake: { background: c.lavender, regions: { cup: c.sky, frosting: c.pink } },
  trace_butterfly: { background: c.mint, regions: { wings: c.orange, body: c.brown } },
  trace_turtle: { background: c.sky, regions: { legs: c.lightGreen, head: c.lightGreen, shell: c.green } },
  trace_tulip: { background: c.lightYellow, regions: { stem: c.green, leaf: c.lightGreen, flower: c.red } },
  trace_ladybug: { background: c.lightGreen, regions: { head: c.black, body: c.red, spots: c.black } },
  trace_arrow: { background: c.lightYellow, regions: { arrow: c.blue } },
  trace_castle: { background: c.sky, regions: { castle: c.grey, door: c.brown } },
  trace_tent: { background: c.darkBlue, regions: { tent: c.orange, door: c.brown } },
  trace_fox: { background: c.lightGreen, regions: { fox: c.orange } },
  trace_trophy: { background: c.lavender, regions: { trophy: c.yellow } },
  trace_lightning: { background: c.darkBlue, regions: { bolt: c.yellow } },
  trace_umbrella: { background: c.sky, regions: { umbrella: c.purple } },
  trace_rocket: { background: c.darkBlue, regions: { rocket: c.white, window: c.sky } },
  trace_crown: { background: c.lavender, regions: { crown: c.yellow } },
  trace_pine_tree: { background: c.sky, regions: { tree: c.green } },
  trace_fish_numbers: { background: c.sky, regions: { fish: c.orange, eye: c.white } },
  trace_gem: { background: c.lavender, regions: { top: c.sky, bottom: c.blue } },
  trace_heart_numbers: { background: c.lightYellow, regions: { heart: c.red } },
};

/** The manifest fields for one page; empty when the page has no color ideas. */
export function colorIdeasFor(pageId: string, regionIds: string[]): {
  suggested: (regionId: string) => string | undefined;
  background?: string;
} {
  const ideas = COLOR_IDEAS[pageId];
  if (!ideas) return { suggested: () => undefined };
  for (const id of regionIds) {
    if (!ideas.regions[id]) throw new Error(`${pageId}: no color idea for region "${id}"`);
  }
  for (const id of Object.keys(ideas.regions)) {
    if (!regionIds.includes(id)) throw new Error(`${pageId}: color idea for unknown region "${id}"`);
  }
  return { suggested: (id) => ideas.regions[id], background: ideas.background };
}
