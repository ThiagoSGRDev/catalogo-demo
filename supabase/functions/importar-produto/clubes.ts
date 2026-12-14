// Base de clubes/seleções conhecidos, usada pela importação de produtos
// pra sugerir a categoria certa quando o time do título ainda não existe
// no catálogo.
//
// Comparação normalizada (minúsculo, sem acento, hífen vira espaço) tanto do título
// quanto das chaves; inclui nomes em inglês (ex.: "Seleção Brazil") e a maioria das
// seleções vendidas em loja de camisa.

function normalizar(texto: string): string {
  return (texto || "")
    .toLowerCase()
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "") // remove acentos
    .replace(/[-_]/g, " ") // hífen/underscore viram espaço
    .replace(/\s+/g, " ")
    .trim();
}

interface InfoClube {
  liga: string;
  subliga?: string;
  continente?: string;
}

// Cada entrada pode ter várias grafias (pt, en, com/sem acento, variações).
const BASE: Array<{ nomes: string[]; info: InfoClube }> = [
  // ---- Europa: principais clubes ----
  { nomes: ["arsenal"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["chelsea"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["liverpool"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["manchester city"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["manchester united"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["tottenham"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["newcastle"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["aston villa"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["west ham"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["everton"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["crystal palace"], info: { liga: "Europa", subliga: "Premier League" } },
  { nomes: ["real madrid"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["barcelona"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["atletico de madrid", "atlético de madrid", "atletico madrid"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["sevilla"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["real sociedad"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["villarreal"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["athletic bilbao"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["valencia"], info: { liga: "Europa", subliga: "La Liga" } },
  { nomes: ["juventus"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["milan", "ac milan"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["inter de milao", "internazionale", "inter milan"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["napoli"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["roma", "as roma"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["lazio"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["atalanta"], info: { liga: "Europa", subliga: "Serie A" } },
  { nomes: ["bayern de munique", "bayern munich", "bayern"], info: { liga: "Europa", subliga: "Bundesliga" } },
  { nomes: ["borussia dortmund"], info: { liga: "Europa", subliga: "Bundesliga" } },
  { nomes: ["rb leipzig"], info: { liga: "Europa", subliga: "Bundesliga" } },
  { nomes: ["bayer leverkusen"], info: { liga: "Europa", subliga: "Bundesliga" } },
  { nomes: ["schalke"], info: { liga: "Europa", subliga: "Bundesliga" } },
  { nomes: ["paris saint germain", "psg"], info: { liga: "Europa", subliga: "Ligue 1" } },
  { nomes: ["marseille", "olympique de marselha"], info: { liga: "Europa", subliga: "Ligue 1" } },
  { nomes: ["lyon"], info: { liga: "Europa", subliga: "Ligue 1" } },
  { nomes: ["monaco"], info: { liga: "Europa", subliga: "Ligue 1" } },
  { nomes: ["porto", "fc porto"], info: { liga: "Europa", subliga: "Primeira Liga" } },
  { nomes: ["benfica"], info: { liga: "Europa", subliga: "Primeira Liga" } },
  { nomes: ["sporting", "sporting cp"], info: { liga: "Europa", subliga: "Primeira Liga" } },
  { nomes: ["ajax"], info: { liga: "Europa", subliga: "Eredivisie" } },
  { nomes: ["psv"], info: { liga: "Europa", subliga: "Eredivisie" } },
  { nomes: ["celtic"], info: { liga: "Europa", subliga: "Scottish Premiership" } },
  { nomes: ["rangers"], info: { liga: "Europa", subliga: "Scottish Premiership" } },

  // ---- Brasil ----
  { nomes: ["flamengo"], info: { liga: "Brasileirão" } },
  { nomes: ["palmeiras"], info: { liga: "Brasileirão" } },
  { nomes: ["corinthians"], info: { liga: "Brasileirão" } },
  { nomes: ["sao paulo"], info: { liga: "Brasileirão" } },
  { nomes: ["santos"], info: { liga: "Brasileirão" } },
  { nomes: ["gremio"], info: { liga: "Brasileirão" } },
  { nomes: ["internacional"], info: { liga: "Brasileirão" } },
  { nomes: ["cruzeiro"], info: { liga: "Brasileirão" } },
  { nomes: ["atletico mineiro", "atletico mg", "galo"], info: { liga: "Brasileirão" } },
  { nomes: ["vasco da gama", "vasco"], info: { liga: "Brasileirão" } },
  { nomes: ["botafogo"], info: { liga: "Brasileirão" } },
  { nomes: ["fluminense"], info: { liga: "Brasileirão" } },
  { nomes: ["bahia"], info: { liga: "Brasileirão" } },
  { nomes: ["fortaleza"], info: { liga: "Brasileirão" } },
  { nomes: ["athletico paranaense", "athletico pr"], info: { liga: "Brasileirão" } },

  // ---- Seleções: América do Sul ----
  { nomes: ["brasil", "brazil"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["argentina"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["uruguai", "uruguay"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["chile"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["colombia"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["peru"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["paraguai", "paraguay"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["bolivia"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["venezuela"], info: { liga: "Seleções", continente: "América do Sul" } },
  { nomes: ["equador", "ecuador"], info: { liga: "Seleções", continente: "América do Sul" } },

  // ---- Seleções: Europa ----
  { nomes: ["alemanha", "germany"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["franca", "france"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["espanha", "spain"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["portugal"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["inglaterra", "england"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["italia", "italy"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["holanda", "paises baixos", "netherlands"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["belgica", "belgium"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["croacia", "croatia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["servia", "serbia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["suica", "switzerland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["austria"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["dinamarca", "denmark"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["suecia", "sweden"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["noruega", "norway"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["polonia", "poland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["turquia", "turkiye", "turkey"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["grecia", "greece"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["ucrania", "ukraine"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["gales", "wales"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["escocia", "scotland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["irlanda", "republic of ireland", "ireland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["irlanda do norte", "northern ireland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["romenia", "romania"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["hungria", "hungary"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["republica tcheca", "tchecoslovaquia", "czech republic", "czechia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["eslovaquia", "slovakia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["eslovenia", "slovenia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["bosnia e herzegovina", "bosnia herzegovina", "bosnia", "bosnia and herzegovina"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["montenegro"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["macedonia do norte", "north macedonia", "macedonia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["albania"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["luxemburgo", "luxembourg"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["islandia", "iceland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["finlandia", "finland"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["russia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["bulgaria"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["georgia"], info: { liga: "Seleções", continente: "Europa" } },
  { nomes: ["kosovo"], info: { liga: "Seleções", continente: "Europa" } },

  // ---- Seleções: América do Norte / Central / Caribe ----
  { nomes: ["mexico"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["estados unidos", "eua", "united states", "usa"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["canada"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["costa rica"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["panama"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["jamaica"], info: { liga: "Seleções", continente: "América do Norte" } },
  { nomes: ["honduras"], info: { liga: "Seleções", continente: "América do Norte" } },

  // ---- Seleções: Ásia ----
  { nomes: ["japao", "japan"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["coreia do sul", "south korea", "korea republic"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["coreia do norte", "north korea"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["arabia saudita", "saudi arabia"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["catar", "qatar"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["ira", "iran"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["iraque", "iraq"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["emirados arabes", "emirados arabes unidos", "uae"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["china"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["india"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["uzbequistao", "uzbekistan"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["vietna", "vietnam"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["tailandia", "thailand"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["indonesia"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["jordania", "jordan"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["libano", "lebanon"], info: { liga: "Seleções", continente: "Ásia" } },
  { nomes: ["siria", "syria"], info: { liga: "Seleções", continente: "Ásia" } },

  // ---- Seleções: África ----
  { nomes: ["marrocos", "morocco"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["argelia", "algeria"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["tunisia"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["egito", "egypt"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["gana", "ghana"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["camaroes", "cameroon"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["costa do marfim", "ivory coast", "cote d ivoire"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["mali"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["senegal"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["nigeria"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["tanzania"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["cabo verde", "cape verde"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["republica democratica do congo", "dr congo", "congo"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["zambia"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["africa do sul", "south africa"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["uganda"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["guine", "guinea"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["gambia"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["angola"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["mocambique", "mozambique"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["burkina faso"], info: { liga: "Seleções", continente: "África" } },
  { nomes: ["namibia"], info: { liga: "Seleções", continente: "África" } },

  // ---- Seleções: Oceania ----
  { nomes: ["australia"], info: { liga: "Seleções", continente: "Oceania" } },
  { nomes: ["nova zelandia", "new zealand"], info: { liga: "Seleções", continente: "Oceania" } },
];

// Índice: forma normalizada -> { nome de exibição, info }. Ordenado por
// tamanho decrescente da chave, pra achar sempre o nome mais específico primeiro.
const INDICE: Array<{ chave: string; nomeExibicao: string; info: InfoClube }> = [];
for (const entrada of BASE) {
  const nomeExibicao = entrada.nomes[0];
  for (const nome of entrada.nomes) {
    INDICE.push({ chave: normalizar(nome), nomeExibicao, info: entrada.info });
  }
}
INDICE.sort((a, b) => b.chave.length - a.chave.length);

export function detectarClubeConhecido(titulo: string): { nome: string; liga: string; subliga?: string; continente?: string } | null {
  const t = normalizar(titulo || "");
  if (!t) return null;

  let melhor: { nome: string; liga: string; subliga?: string; continente?: string } | null = null;
  for (const entrada of INDICE) {
    // \b não lida bem com acentos já removidos, então usa checagem de
    // fronteira manual: a chave não pode estar "colada" em outra palavra.
    const idx = t.indexOf(entrada.chave);
    if (idx === -1) continue;
    const antes = idx === 0 || t[idx - 1] === " ";
    const depoisIdx = idx + entrada.chave.length;
    const depois = depoisIdx >= t.length || t[depoisIdx] === " ";
    if (!antes || !depois) continue;

    if (!melhor || entrada.chave.length > normalizar(melhor.nome).length) {
      melhor = { nome: entrada.nomeExibicao, ...entrada.info };
    }
    break; // INDICE já está ordenado do mais específico pro menos — primeiro match serve
  }
  return melhor;
}
