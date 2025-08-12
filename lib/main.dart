import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mysql1/mysql1.dart';

void main() => runApp(const MyApp());

enum ProductFilter {
  all,
  expired,
  nearExpiration,
}

// ATENÇÃO: Esta classe contém as credenciais do seu banco de dados.
// NUNCA faça isso em um aplicativo real, pois é um grande risco de segurança.
class DatabaseHelper {
  final String _host = 'seu_host';
  final String _user = 'seu_usuario';
  final String _password = 'sua_senha';
  final String _database = 'seu_banco';

  MySqlConnection? _connection;

  Future<MySqlConnection> get connection async {
    if (_connection == null) {
      final settings = ConnectionSettings(
        host: _host,
        port: 3306,
        user: _user,
        password: _password,
        db: _database,
      );
      _connection = await MySqlConnection.connect(settings);
    }
    return _connection!;
  }

  Future<void> closeConnection() async {
    if (_connection != null) {
      await _connection!.close();
      _connection = null;
    }
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Monitorador de Despensa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.teal,
        colorScheme: ColorScheme.fromSwatch(primarySwatch: Colors.teal).copyWith(
          secondary: Colors.amber,
        ),
        scaffoldBackgroundColor: Colors.teal[50],
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.teal[700],
          foregroundColor: Colors.white,
          elevation: 4,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.teal.shade200, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: Colors.teal.shade700, width: 2),
          ),
          labelStyle: TextStyle(color: Colors.teal[800]),
          hintStyle: TextStyle(color: Colors.grey[500]),
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 3,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        ),
        listTileTheme: ListTileThemeData(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: Colors.grey[800],
          contentTextStyle: const TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          actionTextColor: Colors.amberAccent,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

class Produto {
  int? id;
  String nome;
  DateTime validade;
  int quantidade;
  String? categoria;
  String? localArmazenamento;

  Produto({
    this.id,
    required this.nome,
    required this.validade,
    required this.quantidade,
    this.categoria,
    this.localArmazenamento,
  });

  bool get isExpired {
    final hoje = DateTime.now();
    final validadeMidnight = DateTime(validade.year, validade.month, validade.day);
    final hojeMidnight = DateTime(hoje.year, hoje.month, hoje.day);
    return hojeMidnight.isAfter(validadeMidnight);
  }

  bool get pertoDoVencimento {
    final hoje = DateTime.now();
    final validadeMidnight = DateTime(validade.year, validade.month, validade.day);
    final hojeMidnight = DateTime(hoje.year, hoje.month, hoje.day);
    final diasRestantes = validadeMidnight.difference(hojeMidnight).inDays;
    return diasRestantes >= 0 && diasRestantes <= 3 && !isExpired;
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Produto> produtos = [];
  List<Produto> _filteredProdutos = [];

  final DatabaseHelper dbHelper = DatabaseHelper();

  final TextEditingController nomeController = TextEditingController();
  final TextEditingController validadeController = TextEditingController();
  final TextEditingController quantidadeController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController categoriaController = TextEditingController();
  final TextEditingController localArmazenamentoController = TextEditingController();

  ProductFilter _selectedFilter = ProductFilter.all;

  bool _useCategory = false;
  bool _useLocation = false;
  bool _showFilterOptions = false;

  String? _selectedCategoryFilter;
  String? _selectedLocationFilter;

  List<String> _uniqueCategories = ['Todos'];
  List<String> _uniqueLocations = ['Todos'];

  Produto? _editingProduct;
  int? _editingProductIndex;

  @override
  void initState() {
    super.initState();
    _loadProdutos();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    nomeController.dispose();
    validadeController.dispose();
    quantidadeController.dispose();
    categoriaController.dispose();
    localArmazenamentoController.dispose();
    dbHelper.closeConnection();
    super.dispose();
  }

  Future<void> _loadProdutos() async {
    try {
      final conn = await dbHelper.connection;
      final result = await conn.query('SELECT id, nome, validade, quantidade, categoria, localArmazenamento FROM produtos');
      
      List<Produto> loadedProdutos = [];
      for (var row in result) {
        loadedProdutos.add(Produto(
          id: row[0] as int,
          nome: row[1] as String,
          validade: row[2] as DateTime,
          quantidade: row[3] as int,
          categoria: row[4] as String?,
          localArmazenamento: row[5] as String?,
        ));
      }

      setState(() {
        produtos = loadedProdutos;
        _sortProdutos();
        _updateUniqueFilters();
        _applyFilters();
      });
    } catch (e) {
      _showSnackBar('Erro ao carregar produtos do banco de dados.');
      print('Erro ao carregar produtos: $e');
    }
  }

  void _sortProdutos() {
    produtos.sort((a, b) {
      if (a.isExpired && !b.isExpired) return -1;
      if (!a.isExpired && b.isExpired) return 1;
      if (a.pertoDoVencimento && !b.pertoDoVencimento) return -1;
      if (!a.pertoDoVencimento && b.pertoDoVencimento) return 1;
      return a.validade.compareTo(b.validade);
    });
  }

  void _updateUniqueFilters() {
    Set<String> categories = {};
    Set<String> locations = {};

    for (var produto in produtos) {
      if (produto.categoria != null && produto.categoria!.isNotEmpty) {
        categories.add(produto.categoria!);
      }
      if (produto.localArmazenamento != null && produto.localArmazenamento!.isNotEmpty) {
        locations.add(produto.localArmazenamento!);
      }
    }

    setState(() {
      _uniqueCategories = ['Todos', ...categories.toList()..sort()];
      _uniqueLocations = ['Todos', ...locations.toList()..sort()];

      if (_selectedCategoryFilter != null && !_uniqueCategories.contains(_selectedCategoryFilter)) {
        _selectedCategoryFilter = 'Todos';
      }
      if (_selectedLocationFilter != null && !_uniqueLocations.contains(_selectedLocationFilter)) {
        _selectedLocationFilter = 'Todos';
      }
    });
  }

  void _applyFilters() {
    List<Produto> tempFilteredList = produtos;

    final String query = _searchController.text.toLowerCase();
    if (query.isNotEmpty) {
      tempFilteredList = tempFilteredList
          .where((produto) => produto.nome.toLowerCase().contains(query))
          .toList();
    }

    if (_selectedFilter == ProductFilter.expired) {
      tempFilteredList = tempFilteredList.where((produto) => produto.isExpired).toList();
    } else if (_selectedFilter == ProductFilter.nearExpiration) {
      tempFilteredList = tempFilteredList.where((produto) => produto.pertoDoVencimento).toList();
    }

    if (_selectedCategoryFilter != null && _selectedCategoryFilter != 'Todos') {
      tempFilteredList = tempFilteredList
          .where((produto) => produto.categoria == _selectedCategoryFilter)
          .toList();
    }

    if (_selectedLocationFilter != null && _selectedLocationFilter != 'Todos') {
      tempFilteredList = tempFilteredList
          .where((produto) => produto.localArmazenamento == _selectedLocationFilter)
          .toList();
    }

    setState(() {
      _filteredProdutos = tempFilteredList;
    });
  }

  void _onSearchChanged() {
    _applyFilters();
  }

  void _showSnackBar(String message, {Color? backgroundColor, SnackBarAction? action}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor ?? Theme.of(context).snackBarTheme.backgroundColor,
        duration: const Duration(seconds: 2),
        action: action,
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2101),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: Theme.of(context).primaryColor,
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).primaryColor,
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      validadeController.text = DateFormat('yyyy-MM-dd').format(picked);
    }
  }

  Future<void> adicionarOuAtualizarProduto() async {
    final String nome = nomeController.text.trim();
    final DateTime? validade = DateTime.tryParse(validadeController.text);
    final int? quantidade = int.tryParse(quantidadeController.text);
    final String? categoria = _useCategory ? categoriaController.text.trim() : null;
    final String? localArmazenamento = _useLocation ? localArmazenamentoController.text.trim() : null;

    if (nome.isEmpty) {
      _showSnackBar('O nome do produto não pode estar vazio.', backgroundColor: Colors.red[700]);
      return;
    }
    if (validade == null) {
      _showSnackBar('Por favor, selecione uma data de validade válida.', backgroundColor: Colors.red[700]);
      return;
    }
    if (quantidade == null || quantidade <= 0) {
      _showSnackBar('A quantidade deve ser um número inteiro positivo.', backgroundColor: Colors.red[700]);
      return;
    }
    if (_useCategory && (categoria == null || categoria.isEmpty)) {
      _showSnackBar('A categoria não pode estar vazia se a opção estiver marcada.', backgroundColor: Colors.red[700]);
      return;
    }
    if (_useLocation && (localArmazenamento == null || localArmazenamento.isEmpty)) {
      _showSnackBar('O local de armazenamento não pode estar vazio se a opção estiver marcada.', backgroundColor: Colors.red[700]);
      return;
    }

    try {
      final conn = await dbHelper.connection;

      if (_editingProduct != null && _editingProductIndex != null) {
        // Modo de edição
        await conn.query(
          'UPDATE produtos SET nome = ?, validade = ?, quantidade = ?, categoria = ?, localArmazenamento = ? WHERE id = ?',
          [nome, validade, quantidade, categoria, localArmazenamento, _editingProduct!.id],
        );
        _showSnackBar('Produto "$nome" atualizado com sucesso!', backgroundColor: Colors.green[700]);
      } else {
        // Modo de adição
        await conn.query(
          'INSERT INTO produtos (nome, validade, quantidade, categoria, localArmazenamento) VALUES (?, ?, ?, ?, ?)',
          [nome, validade, quantidade, categoria, localArmazenamento],
        );
        _showSnackBar('Produto "$nome" adicionado com sucesso!', backgroundColor: Colors.green[700]);
      }

      await _loadProdutos();

    } catch (e) {
      _showSnackBar('Erro ao salvar produto no banco de dados.', backgroundColor: Colors.red[700]);
      print('Erro ao salvar produto: $e');
    }

    setState(() {
      _editingProduct = null;
      _editingProductIndex = null;
      nomeController.clear();
      validadeController.clear();
      quantidadeController.clear();
      categoriaController.clear();
      localArmazenamentoController.clear();
      _useCategory = false;
      _useLocation = false;
    });
  }

  void _editProduto(Produto produto) {
    setState(() {
      _editingProduct = produto;
      _editingProductIndex = produtos.indexOf(produto);
      nomeController.text = produto.nome;
      validadeController.text = DateFormat('yyyy-MM-dd').format(produto.validade);
      quantidadeController.text = produto.quantidade.toString();
      _useCategory = produto.categoria != null && produto.categoria!.isNotEmpty;
      categoriaController.text = produto.categoria ?? '';
      _useLocation = produto.localArmazenamento != null && produto.localArmazenamento!.isNotEmpty;
      localArmazenamentoController.text = produto.localArmazenamento ?? '';
    });

    Scrollable.ensureVisible(
      context,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      alignment: 0.0,
    );
  }

  void _confirmarBaixaOuExclusao(int index) {
    final Produto produtoParaRemover = _filteredProdutos[index];
    
    if (produtoParaRemover.quantidade > 1) {
      darBaixaProduto(produtoParaRemover);
    } else {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: const Text('Remover Produto?'),
            content: Text('Tem certeza que deseja remover completamente "${produtoParaRemover.nome}" da sua despensa?'),
            actions: <Widget>[
              TextButton(
                child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Remover', style: TextStyle(color: Colors.white)),
                onPressed: () {
                  Navigator.of(context).pop();
                  _removerProdutoCompleto(produtoParaRemover);
                },
              ),
            ],
          );
        },
      );
    }
  }

  Future<void> darBaixaProduto(Produto produto) async {
    try {
      final conn = await dbHelper.connection;
      await conn.query('UPDATE produtos SET quantidade = quantidade - 1 WHERE id = ?', [produto.id]);
      _showSnackBar('Uma unidade de "${produto.nome}" foi removida.');
      await _loadProdutos();
    } catch (e) {
      _showSnackBar('Erro ao dar baixa no produto.', backgroundColor: Colors.red[700]);
      print('Erro ao dar baixa: $e');
    }
  }

  Future<void> _removerProdutoCompleto(Produto produto) async {
    try {
      final conn = await dbHelper.connection;
      await conn.query('DELETE FROM produtos WHERE id = ?', [produto.id]);
      _showSnackBar('"${produto.nome}" foi removido da despensa.');
      await _loadProdutos();
    } catch (e) {
      _showSnackBar('Erro ao remover produto.', backgroundColor: Colors.red[700]);
      print('Erro ao remover: $e');
    }
  }

  Future<void> adicionarUnidade(Produto produto) async {
    try {
      final conn = await dbHelper.connection;
      await conn.query('UPDATE produtos SET quantidade = quantidade + 1 WHERE id = ?', [produto.id]);
      _showSnackBar('Uma unidade de "${produto.nome}" foi adicionada.');
      await _loadProdutos();
    } catch (e) {
      _showSnackBar('Erro ao adicionar unidade.', backgroundColor: Colors.red[700]);
      print('Erro ao adicionar unidade: $e');
    }
  }

  String formatarData(DateTime data) {
    return DateFormat('dd/MM/yyyy').format(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitorador de Despensa'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            TextField(
              controller: nomeController,
              decoration: const InputDecoration(
                labelText: 'Nome do Produto',
                prefixIcon: Icon(Icons.shopping_basket, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: validadeController,
              readOnly: true,
              onTap: () => _selectDate(context),
              decoration: const InputDecoration(
                labelText: 'Data de Validade',
                hintText: 'Toque para selecionar a data',
                prefixIcon: Icon(Icons.calendar_today, size: 20),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: quantidadeController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Quantidade',
                prefixIcon: Icon(Icons.format_list_numbered, size: 20),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Adicionar Categoria (Opcional)', style: TextStyle(fontSize: 14)),
              value: _useCategory,
              onChanged: (bool value) {
                setState(() {
                  _useCategory = value;
                  if (!value) {
                    categoriaController.clear();
                  }
                });
              },
              activeColor: Theme.of(context).primaryColor,
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            if (_useCategory)
              Padding(
                padding: const EdgeInsets.only(bottom: 12.0),
                child: TextField(
                  controller: categoriaController,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    hintText: 'Ex: Laticínios, Grãos',
                    prefixIcon: Icon(Icons.category, size: 20),
                  ),
                ),
              ),
            SwitchListTile(
              title: const Text('Adicionar Local (Opcional)', style: TextStyle(fontSize: 14)),
              value: _useLocation,
              onChanged: (bool value) {
                setState(() {
                  _useLocation = value;
                  if (!value) {
                    localArmazenamentoController.clear();
                  }
                });
              },
              activeColor: Theme.of(context).primaryColor,
              contentPadding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            if (_useLocation)
              Padding(
                padding: const EdgeInsets.only(bottom: 16.0),
                child: TextField(
                  controller: localArmazenamentoController,
                  decoration: const InputDecoration(
                    labelText: 'Local de Armazenamento',
                    hintText: 'Ex: Geladeira, Armário',
                    prefixIcon: Icon(Icons.location_on, size: 20),
                  ),
                ),
              ),
            ElevatedButton.icon(
              onPressed: adicionarOuAtualizarProduto,
              icon: Icon(_editingProduct != null ? Icons.save : Icons.add_shopping_cart, size: 20),
              label: Text(_editingProduct != null ? 'Salvar Edição' : 'Adicionar Produto'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(45),
                backgroundColor: _editingProduct != null ? Theme.of(context).colorScheme.secondary : Theme.of(context).primaryColor,
              ),
            ),
            if (_editingProduct != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _editingProduct = null;
                      _editingProductIndex = null;
                      nomeController.clear();
                      validadeController.clear();
                      quantidadeController.clear();
                      categoriaController.clear();
                      localArmazenamentoController.clear();
                      _useCategory = false;
                      _useLocation = false;
                    });
                  },
                  child: Text('Cancelar Edição', style: TextStyle(color: Theme.of(context).primaryColor)),
                ),
              ),
            const SizedBox(height: 25),
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _showFilterOptions = !_showFilterOptions;
                });
              },
              icon: Icon(_showFilterOptions ? Icons.filter_alt_off : Icons.filter_alt, size: 20),
              label: Text(_showFilterOptions ? 'Esconder Filtros' : 'Mostrar Opções de Filtro'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(45),
                backgroundColor: Theme.of(context).colorScheme.secondary,
                foregroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 20),
            Visibility(
              visible: _showFilterOptions,
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      labelText: 'Pesquisar Produto',
                      hintText: 'Digite o nome do produto',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 20),
                              onPressed: () {
                                _searchController.clear();
                                _applyFilters();
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8.0,
                      runSpacing: 8.0,
                      children: [
                        SegmentedButton<ProductFilter>(
                          segments: const <ButtonSegment<ProductFilter>>[
                            ButtonSegment<ProductFilter>(
                              value: ProductFilter.all,
                              label: Text('Todos', style: TextStyle(fontSize: 12)),
                              icon: Icon(Icons.list, size: 16),
                            ),
                            ButtonSegment<ProductFilter>(
                              value: ProductFilter.nearExpiration,
                              label: Text('Vence em Breve', style: TextStyle(fontSize: 12)),
                              icon: Icon(Icons.warning_amber, size: 16),
                            ),
                            ButtonSegment<ProductFilter>(
                              value: ProductFilter.expired,
                              label: Text('Vencidos', style: TextStyle(fontSize: 12)),
                              icon: Icon(Icons.dangerous, size: 16),
                            ),
                          ],
                          selected: <ProductFilter>{_selectedFilter},
                          onSelectionChanged: (Set<ProductFilter> newSelection) {
                            setState(() {
                              _selectedFilter = newSelection.first;
                              _applyFilters();
                            });
                          },
                          style: SegmentedButton.styleFrom(
                            foregroundColor: Colors.teal[800],
                            selectedForegroundColor: Colors.white,
                            selectedBackgroundColor: Colors.teal,
                            side: BorderSide(color: Colors.teal.shade200),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width / 2 - 20),
                          child: DropdownButtonFormField<String>(
                            value: _selectedCategoryFilter ?? 'Todos',
                            decoration: const InputDecoration(
                              labelText: 'Categoria',
                              prefixIcon: Icon(Icons.category, size: 20),
                              contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                            ),
                            items: _uniqueCategories.map((String category) {
                              return DropdownMenuItem<String>(
                                value: category,
                                child: Text(category, style: const TextStyle(fontSize: 14)),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              setState(() {
                                _selectedCategoryFilter = newValue;
                                _applyFilters();
                              });
                            },
                            isDense: true,
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width / 2 - 20),
                          child: DropdownButtonFormField<String>(
                            value: _selectedLocationFilter ?? 'Todos',
                            decoration: const InputDecoration(
                              labelText: 'Local',
                              prefixIcon: Icon(Icons.location_on, size: 20),
                              contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                            ),
                            items: _uniqueLocations.map((String location) {
                              return DropdownMenuItem<String>(
                                value: location,
                                child: Text(location, style: const TextStyle(fontSize: 14)),
                              );
                            }).toList(),
                            onChanged: (String? newValue) {
                              setState(() {
                                _selectedLocationFilter = newValue;
                                _applyFilters();
                              });
                            },
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
            const Text(
              'Meus Produtos na Despensa',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.teal,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 15),
            Expanded(
              child: _filteredProdutos.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _searchController.text.isEmpty &&
                                    _selectedFilter == ProductFilter.all &&
                                    (_selectedCategoryFilter == null || _selectedCategoryFilter == 'Todos') &&
                                    (_selectedLocationFilter == null || _selectedLocationFilter == 'Todos')
                                ? Icons.inbox_outlined
                                : Icons.search_off,
                            size: 70,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchController.text.isEmpty &&
                                    _selectedFilter == ProductFilter.all &&
                                    (_selectedCategoryFilter == null || _selectedCategoryFilter == 'Todos') &&
                                    (_selectedLocationFilter == null || _selectedLocationFilter == 'Todos')
                                ? 'Sua despensa está vazia!\nAdicione alguns produtos para começar.'
                                : 'Nenhum produto encontrado com os filtros selecionados.',
                            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filteredProdutos.length,
                      itemBuilder: (context, index) {
                        final produto = _filteredProdutos[index];
                        Color? cardColor;
                        String statusText = '';
                        Color? statusTextColor;
                        IconData statusIcon = Icons.check_circle_outline;

                        if (produto.isExpired) {
                          cardColor = Colors.red[100];
                          statusText = 'Vencido!';
                          statusTextColor = Colors.red[700];
                          statusIcon = Icons.dangerous;
                        } else if (produto.pertoDoVencimento) {
                          cardColor = Colors.amber[100];
                          statusText = 'Vence em breve!';
                          statusTextColor = Colors.amber[700];
                          statusIcon = Icons.warning_amber;
                        } else {
                          cardColor = Colors.green[50];
                          statusText = 'Na validade';
                          statusTextColor = Colors.green[700];
                        }

                        return Card(
                          color: cardColor,
                          child: Dismissible(
                            key: Key(produto.id.toString()),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: const Icon(Icons.delete, color: Colors.white),
                            ),
                            onDismissed: (direction) {
                              _removerProdutoCompleto(produto);
                            },
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              leading: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    statusIcon,
                                    color: statusTextColor,
                                  ),
                                ],
                              ),
                              title: Text(
                                produto.nome,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Validade: ${formatarData(produto.validade)}',
                                    style: TextStyle(color: statusTextColor),
                                  ),
                                  if (produto.categoria != null && produto.categoria!.isNotEmpty)
                                    Text('Categoria: ${produto.categoria}'),
                                  if (produto.localArmazenamento != null && produto.localArmazenamento!.isNotEmpty)
                                    Text('Local: ${produto.localArmazenamento}'),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                                    onPressed: () => _confirmarBaixaOuExclusao(index),
                                  ),
                                  Text(
                                    '${produto.quantidade}',
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle_outline, color: Colors.green),
                                    onPressed: () => adicionarUnidade(produto),
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.edit, color: Theme.of(context).colorScheme.secondary),
                                    onPressed: () => _editProduto(produto),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}