import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------- Cores (tema escuro + dourado/laranja) ----------
const gold = Color(0xFFF5B800);
const bg = Color(0xFF0B0E14);
const card = Color(0xFF16181F);

// ---------- Dados ----------
class Categoria {
  final String id; // precisa bater com "categoria" no JSON
  final String nome, emoji, descricao;
  const Categoria(this.id, this.nome, this.emoji, this.descricao);
}

const categorias = [
  Categoria('banco', 'Banco de Dados', '🗄️', 'SQL, tabelas, chaves e JOINs'),
  Categoria('logica', 'Lógica de Programação', '🧠',
      'Condições, laços e operadores'),
];

// Modo misto: usa as duas categorias juntas.
const modoEndless = Categoria('endless', 'Modo Endless', '♾️',
    'Banco + Lógica misturados. Errou, acabou!');

class Nivel {
  final String id; // precisa bater com "nivel" no JSON
  final String nome;
  final int xp; // XP por resposta certa
  const Nivel(this.id, this.nome, this.xp);
}

const niveis = [
  Nivel('facil', 'Fácil', 10),
  Nivel('medio', 'Médio', 20),
  Nivel('dificil', 'Difícil', 30),
];

class Scene {
  final String categoria, nivel, story, question, explanation;
  final List<String> options;
  final int answer; // índice da opção correta

  const Scene({
    required this.categoria,
    required this.nivel,
    required this.story,
    required this.question,
    required this.options,
    required this.answer,
    required this.explanation,
  });

  factory Scene.fromJson(Map<String, dynamic> j) => Scene(
        categoria: j['categoria'],
        nivel: j['nivel'],
        story: j['historia'],
        question: j['pergunta'],
        options: List<String>.from(j['opcoes']),
        answer: j['resposta'],
        explanation: j['explicacao'],
      );
}

late List<Scene> todasCenas;

List<Scene> filtrarCenas({String? categoria, String? nivel}) => todasCenas
    .where((s) =>
        (categoria == null || s.categoria == categoria) &&
        (nivel == null || s.nivel == nivel))
    .toList();

// ---------- XP salvo no aparelho ----------
const _xpKey = 'xp_total';

Future<int> carregarXp() async {
  final p = await SharedPreferences.getInstance();
  return p.getInt(_xpKey) ?? 0;
}

Future<void> salvarXp(int ganho) async {
  final p = await SharedPreferences.getInstance();
  await p.setInt(_xpKey, (p.getInt(_xpKey) ?? 0) + ganho);
}

// ---------- Recorde do Endless (maior sequência de acertos) ----------
const _recordeKey = 'recorde_endless';

Future<int> carregarRecorde() async {
  final p = await SharedPreferences.getInstance();
  return p.getInt(_recordeKey) ?? 0;
}

Future<void> salvarRecorde(int acertos) async {
  final p = await SharedPreferences.getInstance();
  await p.setInt(_recordeKey, acertos);
}

Nivel nivelPorId(String id) => niveis.firstWhere((n) => n.id == id);

// ---------- Nível do jogador (calculado a partir do XP total) ----------
const xpPorNivel = 100;
const titulos = [
  'Aprendiz',
  'Escudeiro',
  'Aventureiro',
  'Cavaleiro',
  'Mestre dos Dados',
  'Lenda',
];

int nivelDoJogador(int xp) => xp ~/ xpPorNivel + 1;
double progressoNivel(int xp) => (xp % xpPorNivel) / xpPorNivel;

String tituloDoJogador(int xp) {
  final i = nivelDoJogador(xp) - 1;
  return titulos[i < titulos.length ? i : titulos.length - 1];
}

// ---------- Início ----------
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final texto = await rootBundle.loadString('assets/perguntas.json');
  todasCenas = (jsonDecode(texto) as List)
      .map((e) => Scene.fromJson(e as Map<String, dynamic>))
      .toList();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Dungeon de Dados',
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: bg,
          colorScheme: const ColorScheme.dark(primary: gold),
        ),
        home: const HomeScreen(),
      );
}

// ---------- Tela inicial (menu principal) ----------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int xpTotal = 0;
  int recorde = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final xp = await carregarXp();
    final rec = await carregarRecorde();
    if (!mounted) return;
    setState(() {
      xpTotal = xp;
      recorde = rec;
    });
  }

  Future<void> _abrirEndless() async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => const EndlessScreen()));
    _carregar();
  }

  Future<void> _abrirCategoria(Categoria c) async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => LevelScreen(categoria: c)));
    _carregar(); // atualiza o XP ao voltar
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Text('✨ RPG DE APRENDIZADO',
                    style: TextStyle(
                        color: gold,
                        letterSpacing: 3,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text('DUNGEON DE DADOS',
                    textAlign: TextAlign.center,
                    style:
                        TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                const SizedBox(height: 24),
                PlayerCard(xp: xpTotal),
                const SizedBox(height: 28),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Escolha a categoria',
                      style: TextStyle(color: Colors.white70, fontSize: 16)),
                ),
                const SizedBox(height: 12),
                for (final c in categorias)
                  CategoryCard(
                    categoria: c,
                    info: '${filtrarCenas(categoria: c.id).length} perguntas',
                    onTap: () => _abrirCategoria(c),
                  ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Desafio',
                      style: TextStyle(color: Colors.white70, fontSize: 16)),
                ),
                const SizedBox(height: 12),
                CategoryCard(
                  categoria: modoEndless,
                  info: 'Recorde: $recorde acertos seguidos',
                  onTap: _abrirEndless,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Escolha de dificuldade ----------
class LevelScreen extends StatelessWidget {
  final Categoria categoria;
  const LevelScreen({super.key, required this.categoria});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: bg, title: Text(categoria.nome)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('${categoria.emoji}  ${categoria.descricao}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 28),
            const Text('Escolha a dificuldade',
                style: TextStyle(
                    color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            for (final n in niveis)
              // só mostra níveis que têm perguntas nessa categoria
              if (filtrarCenas(categoria: categoria.id, nivel: n.id).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GradientButton(
                    label: '${n.nome} (+${n.xp} XP)',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) =>
                              GameScreen(categoria: categoria, nivel: n)),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

// ---------- Tela do jogo ----------
class GameScreen extends StatefulWidget {
  final Categoria categoria;
  final Nivel nivel;
  const GameScreen({super.key, required this.categoria, required this.nivel});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final List<Scene> cenas =
      filtrarCenas(categoria: widget.categoria.id, nivel: widget.nivel.id);

  int index = 0;
  int hp = 3;
  int xp = 0;
  int? selected;

  Scene get scene => cenas[index];
  bool get answered => selected != null;

  void choose(int i) {
    if (answered) return;
    setState(() {
      selected = i;
      if (i == scene.answer) {
        xp += widget.nivel.xp;
      } else {
        hp--;
      }
    });
  }

  Future<void> next() async {
    final fim = hp == 0 || index == cenas.length - 1;
    if (fim) {
      await salvarXp(xp);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ResultScreen(won: hp > 0, xp: xp)),
      );
      return;
    }
    setState(() {
      index++;
      selected = null;
    });
  }

  Color optionColor(int i) {
    if (!answered) return card;
    if (i == scene.answer) return const Color(0xFF14532D);
    if (i == selected) return const Color(0xFF7F1D1D);
    return card;
  }

  @override
  Widget build(BuildContext context) {
    final ultima = hp == 0 || index == cenas.length - 1;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        title: Text('${widget.nivel.nome} · ${index + 1}/${cenas.length}'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('${'❤️' * hp}   ⭐ $xp',
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: gold),
              ),
              child: Text(scene.story,
                  style: const TextStyle(fontSize: 17, height: 1.4)),
            ),
            const SizedBox(height: 20),
            Text(scene.question,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: gold)),
            const SizedBox(height: 12),
            for (int i = 0; i < scene.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: optionColor(i),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => choose(i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(scene.options[i],
                          style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
              ),
            if (answered) ...[
              const SizedBox(height: 8),
              Text(
                (selected == scene.answer ? '✅ Correto! ' : '❌ Errou. ') +
                    scene.explanation,
                style: const TextStyle(fontSize: 16, color: Colors.white70),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: ultima ? 'Ver resultado' : 'Continuar',
                onTap: next,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------- Resultado ----------
class ResultScreen extends StatelessWidget {
  final bool won;
  final int xp;
  const ResultScreen({super.key, required this.won, required this.xp});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(won ? '🏆' : '💀', style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              Text(won ? 'Masmorra concluída!' : 'Fim de jogo',
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('XP ganho: $xp (salvo!)',
                  style: const TextStyle(fontSize: 18, color: gold)),
              const SizedBox(height: 32),
              GradientButton(
                label: 'Voltar ao início',
                onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- Cartão do jogador ----------
class PlayerCard extends StatelessWidget {
  final int xp;
  const PlayerCard({super.key, required this.xp});

  @override
  Widget build(BuildContext context) {
    final nivel = nivelDoJogador(xp);
    final atual = xp % xpPorNivel;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: gold,
                child: Text('$nivel',
                    style: const TextStyle(
                        color: bg, fontSize: 22, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tituloDoJogador(xp),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  Text('⭐ $xp XP total',
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progressoNivel(xp),
              minHeight: 10,
              backgroundColor: Colors.white12,
              color: gold,
            ),
          ),
          const SizedBox(height: 6),
          Text('$atual / $xpPorNivel XP para o nível ${nivel + 1}',
              style: const TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ),
    );
  }
}

// ---------- Cartão de categoria ----------
class CategoryCard extends StatelessWidget {
  final Categoria categoria;
  final String info; // linha pequena em dourado (ex.: nº de perguntas)
  final VoidCallback onTap;
  const CategoryCard({
    super.key,
    required this.categoria,
    required this.info,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold),
            ),
            child: Row(
              children: [
                Text(categoria.emoji, style: const TextStyle(fontSize: 36)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(categoria.nome,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(categoria.descricao,
                          style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 4),
                      Text(info,
                          style: const TextStyle(color: gold, fontSize: 13)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white54),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------- Botão laranja ----------
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const GradientButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFB9300), Color(0xFFEF4A0A)]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white)),
      ),
    );
  }
}

// ---------- Modo Endless (mistura as categorias, errou = fim) ----------
class EndlessScreen extends StatefulWidget {
  const EndlessScreen({super.key});

  @override
  State<EndlessScreen> createState() => _EndlessScreenState();
}

class _EndlessScreenState extends State<EndlessScreen> {
  final _rnd = Random();
  late final List<Scene> restantes = List.of(todasCenas);

  late Scene scene;
  int acertos = 0;
  int pontos = 0;
  int? selected;
  bool zerou = false; // acabaram as perguntas

  @override
  void initState() {
    super.initState();
    scene = _sortear()!;
  }

  // A dificuldade sobe conforme a sequência de acertos:
  // 0-9 fácil, 10-24 médio, 25+ difícil. Sem repetir perguntas.
  Scene? _sortear() {
    final alvo = acertos < 10 ? 'facil' : (acertos < 25 ? 'medio' : 'dificil');
    final doNivel = restantes.where((s) => s.nivel == alvo).toList();
    final pool = doNivel.isNotEmpty ? doNivel : restantes;
    if (pool.isEmpty) return null;
    final s = pool[_rnd.nextInt(pool.length)];
    restantes.remove(s);
    return s;
  }

  bool get answered => selected != null;
  bool get errou => answered && selected != scene.answer;

  void choose(int i) {
    if (answered) return;
    setState(() {
      selected = i;
      if (i == scene.answer) {
        acertos++;
        pontos += nivelPorId(scene.nivel).xp;
      }
    });
  }

  Future<void> next() async {
    if (!errou) {
      final prox = _sortear();
      if (prox != null) {
        setState(() {
          scene = prox;
          selected = null;
        });
        return;
      }
      zerou = true; // respondeu todas sem errar
    }
    await _finalizar();
  }

  Future<void> _finalizar() async {
    await salvarXp(pontos);
    final antigo = await carregarRecorde();
    final novoRecorde = acertos > antigo;
    if (novoRecorde) await salvarRecorde(acertos);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => EndlessResultScreen(
          acertos: acertos,
          pontos: pontos,
          recorde: novoRecorde ? acertos : antigo,
          novoRecorde: novoRecorde,
          zerou: zerou,
        ),
      ),
    );
  }

  Color optionColor(int i) {
    if (!answered) return card;
    if (i == scene.answer) return const Color(0xFF14532D);
    if (i == selected) return const Color(0xFF7F1D1D);
    return card;
  }

  @override
  Widget build(BuildContext context) {
    final cat = categorias.firstWhere((c) => c.id == scene.categoria);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        title: const Text('♾️ Endless'),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('🔥 $acertos   ⭐ $pontos',
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('${cat.emoji} ${cat.nome} · ${nivelPorId(scene.nivel).nome}',
                style: const TextStyle(color: Colors.white54, fontSize: 14)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: gold),
              ),
              child: Text(scene.story,
                  style: const TextStyle(fontSize: 17, height: 1.4)),
            ),
            const SizedBox(height: 20),
            Text(scene.question,
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: gold)),
            const SizedBox(height: 12),
            for (int i = 0; i < scene.options.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: optionColor(i),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => choose(i),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(scene.options[i],
                          style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ),
              ),
            if (answered) ...[
              const SizedBox(height: 8),
              Text(
                (errou ? '❌ Errou. ' : '✅ Correto! ') + scene.explanation,
                style: const TextStyle(fontSize: 16, color: Colors.white70),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: errou ? 'Ver resultado' : 'Próxima',
                onTap: next,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------- Resultado do Endless ----------
class EndlessResultScreen extends StatelessWidget {
  final int acertos, pontos, recorde;
  final bool novoRecorde, zerou;
  const EndlessResultScreen({
    super.key,
    required this.acertos,
    required this.pontos,
    required this.recorde,
    required this.novoRecorde,
    required this.zerou,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(zerou ? '👑' : (novoRecorde ? '🏆' : '💀'),
                  style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 12),
              Text(zerou ? 'Você zerou o Endless!' : 'Fim da sequência',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Text('🔥 $acertos acertos seguidos',
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(novoRecorde ? 'Novo recorde!' : 'Recorde: $recorde',
                  style: const TextStyle(fontSize: 18, color: gold)),
              const SizedBox(height: 8),
              Text('XP ganho: $pontos (salvo!)',
                  style: const TextStyle(fontSize: 16, color: Colors.white70)),
              const SizedBox(height: 32),
              GradientButton(
                label: 'Voltar ao início',
                onTap: () => Navigator.popUntil(context, (r) => r.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}