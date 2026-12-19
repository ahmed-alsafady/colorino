/**
 * Letter tracing pages (spec/trace-pages-v1.md §2 shelves `abc` and
 * `arabic`): each letter's strokes in writing order, as centre lines the
 * child follows. Coordinates are on the 1200 x 1600 page; letters sit in
 * roughly x 260–940, y 350–1250. Arabic letters are their isolated forms,
 * written right to left; their dots are small rings traced (or tapped)
 * after the body.
 */
import { curve, type Pt } from './draw.js';

export interface LetterStroke {
  points: Pt[];
}

export interface Letter {
  /** Page id suffix: trace_letter_<key> or trace_arabic_<key>. */
  key: string;
  /** The letter itself, for titles. */
  glyph: string;
  /** Arabic name of the letter, for its Arabic title (Arabic letters only). */
  arName?: string;
  strokes: Pt[][];
}

const line = (...p: Pt[]): Pt[] => p;
const smooth = (...p: Pt[]): Pt[] => curve(p);
const join = (...parts: Pt[][]): Pt[] => {
  const out: Pt[] = [];
  for (const part of parts) {
    for (const q of part) {
      const last = out[out.length - 1];
      if (!last || Math.hypot(last[0] - q[0], last[1] - q[1]) > 0.5) out.push(q);
    }
  }
  return out;
};

/** An ellipse arc, angles in degrees (0 = right, 90 = down), either direction. */
function earc(cx: number, cy: number, rx: number, ry: number, fromDeg: number, toDeg: number): Pt[] {
  const steps = Math.max(8, Math.round(((Math.abs(toDeg - fromDeg) / 360) * 2 * Math.PI * Math.max(rx, ry)) / 8));
  return Array.from({ length: steps + 1 }, (_, i) => {
    const a = ((fromDeg + ((toDeg - fromDeg) * i) / steps) * Math.PI) / 180;
    return [cx + rx * Math.cos(a), cy + ry * Math.sin(a)] as Pt;
  });
}

/** A small ring for an Arabic letter's dot, started at its top, drawn anticlockwise. */
export const DOT_RADIUS = 22;
const dot = (x: number, y: number): Pt[] => earc(x, y, DOT_RADIUS, DOT_RADIUS, -90, -450);

const T = 350;
const B = 1250;
const M = 800;

export const ENGLISH_LETTERS: Letter[] = [
  { key: 'a', glyph: 'A', strokes: [line([600, T], [310, B]), line([600, T], [890, B]), line([420, 920], [780, 920])] },
  {
    key: 'b',
    glyph: 'B',
    strokes: [line([340, T], [340, B]), join([[340, T]], earc(590, 570, 220, 220, -90, 90), [[340, 790]]), join([[340, 790]], earc(610, 1020, 240, 230, -90, 90), [[340, B]])],
  },
  { key: 'c', glyph: 'C', strokes: [earc(620, M, 320, 450, -40, -320)] },
  { key: 'd', glyph: 'D', strokes: [line([340, T], [340, B]), join([[340, T]], earc(500, M, 380, 450, -90, 90), [[340, B]])] },
  { key: 'e', glyph: 'E', strokes: [line([340, T], [340, B]), line([340, T], [860, T]), line([340, M], [780, M]), line([340, B], [860, B])] },
  { key: 'f', glyph: 'F', strokes: [line([340, T], [340, B]), line([340, T], [860, T]), line([340, M], [780, M])] },
  { key: 'g', glyph: 'G', strokes: [earc(600, M, 300, 450, -40, -360), line([900, M], [640, M])] },
  { key: 'h', glyph: 'H', strokes: [line([320, T], [320, B]), line([880, T], [880, B]), line([320, M], [880, M])] },
  { key: 'i', glyph: 'I', strokes: [line([600, T], [600, B]), line([420, T], [780, T]), line([420, B], [780, B])] },
  { key: 'j', glyph: 'J', strokes: [join(line([780, T], [780, 1000]), earc(560, 1000, 220, 250, 0, 180))] },
  { key: 'k', glyph: 'K', strokes: [line([340, T], [340, B]), line([860, T], [340, 860]), line([520, 690], [880, B])] },
  { key: 'l', glyph: 'L', strokes: [line([360, T], [360, B], [860, B])] },
  { key: 'm', glyph: 'M', strokes: [line([290, B], [290, T], [600, 860], [910, T], [910, B])] },
  { key: 'n', glyph: 'N', strokes: [line([320, B], [320, T], [880, B], [880, T])] },
  { key: 'o', glyph: 'O', strokes: [earc(600, M, 320, 450, -90, -450)] },
  { key: 'p', glyph: 'P', strokes: [line([340, T], [340, B]), join([[340, T]], earc(590, 580, 230, 230, -90, 90), [[340, 810]])] },
  { key: 'q', glyph: 'Q', strokes: [earc(600, M, 320, 450, -90, -450), line([660, 1060], [900, 1300])] },
  {
    key: 'r',
    glyph: 'R',
    strokes: [line([340, T], [340, B]), join([[340, T]], earc(590, 580, 230, 230, -90, 90), [[340, 810]]), line([560, 810], [880, B])],
  },
  { key: 's', glyph: 'S', strokes: [join(earc(600, 575, 250, 225, -25, -270), earc(600, 1025, 270, 225, -90, 155))] },
  { key: 't', glyph: 'T', strokes: [line([300, T], [900, T]), line([600, T], [600, B])] },
  { key: 'u', glyph: 'U', strokes: [join(line([320, T], [320, 950]), earc(600, 950, 280, 300, 180, 0), line([880, 950], [880, T]))] },
  { key: 'v', glyph: 'V', strokes: [line([300, T], [600, B], [900, T])] },
  { key: 'w', glyph: 'W', strokes: [line([250, T], [420, B], [600, 640], [780, B], [950, T])] },
  { key: 'x', glyph: 'X', strokes: [line([320, T], [880, B]), line([880, T], [320, B])] },
  { key: 'y', glyph: 'Y', strokes: [line([320, T], [600, M]), line([880, T], [600, M]), line([600, M], [600, B])] },
  { key: 'z', glyph: 'Z', strokes: [line([320, T], [880, T], [320, B], [880, B])] },
];

// Bodies shared by letters that differ only in their dots.
const baBody = smooth([900, 760], [890, 900], [800, 970], [600, 985], [400, 970], [300, 900], [290, 780]);
const jeemBody = smooth([380, 600], [560, 560], [740, 600], [560, 700], [400, 830], [320, 1000], [420, 1180], [650, 1240], [870, 1150]);
const dalBody = smooth([470, 560], [620, 760], [700, 900], [620, 985], [400, 975]);
const raBody = smooth([660, 680], [670, 850], [610, 1010], [460, 1140], [300, 1190]);
const seenBody = smooth(
  [960, 740], [945, 900], [885, 960], [830, 905], [810, 790], [790, 905], [735, 960], [680, 905], [660, 790], [640, 930], [560, 1010], [440, 1050], [320, 1000], [280, 870],
);
const sadBody = smooth([620, 960], [700, 800], [860, 750], [970, 840], [900, 950], [700, 960], [600, 900], [560, 1000], [440, 1060], [320, 1010], [280, 880]);
const taBody = smooth([420, 970], [520, 820], [700, 760], [870, 830], [860, 950], [620, 975], [420, 970]);
const ainBody = smooth([800, 560], [670, 490], [540, 570], [580, 690], [780, 740], [560, 780], [420, 900], [420, 1080], [580, 1200], [830, 1180]);
const faBody = smooth([860, 790], [780, 710], [830, 610], [940, 650], [930, 780], [860, 830], [600, 840], [360, 830], [280, 740]);
const qafBody = smooth([770, 790], [690, 710], [740, 610], [850, 640], [840, 780], [800, 890], [720, 1060], [560, 1160], [400, 1130], [310, 1000]);
const nunBody = smooth([880, 740], [900, 900], [800, 1070], [600, 1110], [400, 1070], [300, 900], [320, 740]);

export const ARABIC_LETTERS: Letter[] = [
  { key: 'alif', glyph: 'أ', arName: 'الألف', strokes: [line([600, 720], [600, 1280]), smooth([670, 400], [600, 355], [545, 400], [580, 460], [670, 465], [520, 530])] },
  { key: 'ba', glyph: 'ب', arName: 'الباء', strokes: [baBody, dot(600, 1140)] },
  { key: 'ta', glyph: 'ت', arName: 'التاء', strokes: [baBody, dot(680, 650), dot(520, 650)] },
  { key: 'tha', glyph: 'ث', arName: 'الثاء', strokes: [baBody, dot(600, 520), dot(680, 660), dot(520, 660)] },
  { key: 'jeem', glyph: 'ج', arName: 'الجيم', strokes: [jeemBody, dot(610, 960)] },
  { key: 'hha', glyph: 'ح', arName: 'الحاء', strokes: [jeemBody] },
  { key: 'kha', glyph: 'خ', arName: 'الخاء', strokes: [jeemBody, dot(560, 440)] },
  { key: 'dal', glyph: 'د', arName: 'الدال', strokes: [dalBody] },
  { key: 'thal', glyph: 'ذ', arName: 'الذال', strokes: [dalBody, dot(470, 430)] },
  { key: 'ra', glyph: 'ر', arName: 'الراء', strokes: [raBody] },
  { key: 'zay', glyph: 'ز', arName: 'الزاي', strokes: [raBody, dot(660, 540)] },
  { key: 'seen', glyph: 'س', arName: 'السين', strokes: [seenBody] },
  { key: 'sheen', glyph: 'ش', arName: 'الشين', strokes: [seenBody, dot(810, 450), dot(890, 590), dot(730, 590)] },
  { key: 'sad', glyph: 'ص', arName: 'الصاد', strokes: [sadBody] },
  { key: 'dad', glyph: 'ض', arName: 'الضاد', strokes: [sadBody, dot(820, 610)] },
  { key: 'tta', glyph: 'ط', arName: 'الطاء', strokes: [taBody, line([520, 400], [520, 900])] },
  { key: 'dha', glyph: 'ظ', arName: 'الظاء', strokes: [taBody, line([520, 400], [520, 900]), dot(700, 620)] },
  { key: 'ain', glyph: 'ع', arName: 'العين', strokes: [ainBody] },
  { key: 'ghain', glyph: 'غ', arName: 'الغين', strokes: [ainBody, dot(670, 330)] },
  { key: 'fa', glyph: 'ف', arName: 'الفاء', strokes: [faBody, dot(840, 440)] },
  { key: 'qaf', glyph: 'ق', arName: 'القاف', strokes: [qafBody, dot(840, 450), dot(690, 450)] },
  {
    key: 'kaf',
    glyph: 'ك',
    arName: 'الكاف',
    strokes: [smooth([860, 380], [865, 800], [840, 950], [700, 1005], [450, 1005], [330, 960], [295, 820]), smooth([660, 610], [590, 570], [545, 615], [585, 670], [665, 675], [520, 740])],
  },
  { key: 'lam', glyph: 'ل', arName: 'اللام', strokes: [smooth([760, T], [765, 800], [750, 1000], [680, 1120], [530, 1170], [380, 1110], [330, 980])] },
  { key: 'meem', glyph: 'م', arName: 'الميم', strokes: [smooth([610, 890], [470, 820], [480, 640], [640, 570], [800, 650], [790, 830], [650, 900], [460, 925], [330, 990], [300, 1110], [300, 1320])] },
  { key: 'nun', glyph: 'ن', arName: 'النون', strokes: [nunBody, dot(600, 760)] },
  { key: 'ha', glyph: 'ه', arName: 'الهاء', strokes: [smooth([600, 640], [790, 760], [790, 950], [600, 1010], [410, 950], [410, 760], [600, 640])] },
  { key: 'waw', glyph: 'و', arName: 'الواو', strokes: [smooth([700, 880], [560, 860], [480, 740], [560, 600], [710, 600], [810, 720], [805, 900], [740, 1060], [600, 1180], [390, 1230])] },
  {
    key: 'ya',
    glyph: 'ي',
    arName: 'الياء',
    strokes: [smooth([900, 500], [790, 560], [760, 670], [830, 770], [900, 870], [870, 970], [740, 1040], [560, 1060], [390, 1020], [300, 920], [320, 810]), dot(680, 1200), dot(520, 1200)],
  },
];
