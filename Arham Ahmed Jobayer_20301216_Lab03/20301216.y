%{
#include "symbol_info.h"
#include "symbol_table.h"
#define YYSTYPE symbol_info*

int yyparse(void);
int yylex(void);
extern FILE *yyin;

ofstream outlog;      // Log file stream (already implemented)
ofstream error_out;   // Error file stream for semantic errors
int lines = 1;        // Line counter
int error_count = 0;  // Error counter
symbol_table st(10, &outlog); // Symbol table
vector<symbol_info *> params; // Function parameters
int param_count = 0;  // Parameter count

void yyerror(char *s) {
    outlog << "At line " << lines << " " << s << endl << endl;
}
%}

%token IF ELSE FOR WHILE DO BREAK INT CHAR FLOAT DOUBLE VOID RETURN SWITCH CASE DEFAULT CONTINUE PRINTLN ADDOP MULOP INCOP DECOP RELOP ASSIGNOP LOGICOP NOT LPAREN RPAREN LCURL RCURL LTHIRD RTHIRD COMMA SEMICOLON CONST_INT CONST_FLOAT ID
%nonassoc LOWER_THAN_ELSE
%nonassoc IFX
%nonassoc ELSE

%%

start : program
    {
        outlog << "At line no: " << lines << " start : program " << endl << endl;
        outlog << "Symbol Table" << endl << endl;
        st.print_all_scopes();
        $$ = nullptr; // No need to set $$ as this is the start rule
    }
    ;

program : program unit
    {
        outlog << "At line no: " << lines << " program : program unit " << endl << endl;
        outlog << $1->get_name() << "\n" << $2->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "\n" + $2->get_name(), "program");
    }
    | unit
    {
        outlog << "At line no: " << lines << " program : unit " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "program");
    }
    ;

unit : var_declaration
    {
        outlog << "At line no: " << lines << " unit : var_declaration " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "unit");
    }
    | func_definition
    {
        outlog << "At line no: " << lines << " unit : func_definition " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "unit");
    }
    ;

func_definition : type_specifier ID LPAREN parameter_list RPAREN
    {
        $2->set_symbol_type("Function Definition");
        $2->set_return_type($1->get_name());
        vector<string> param_types;
        for (auto p : params) {
            param_types.push_back(p->get_return_type());
        }
        $2->set_params(param_types);
        if (!st.insert($2)) {
            error_out << "At line no: " << lines << " Multiple declaration of function " << $2->get_name() << endl;
            error_count++;
        }
    }
    compound_statement
    {
        outlog << "At line no: " << lines << " func_definition : type_specifier ID LPAREN parameter_list RPAREN compound_statement " << endl << endl;
        outlog << $1->get_name() << " " << $2->get_name() << "(" << $4->get_name() << ")\n" << $7->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + " " + $2->get_name() + "(" + $4->get_name() + ")\n" + $7->get_name(), "func_def");
    }
    | type_specifier ID LPAREN RPAREN
    {
        $2->set_symbol_type("Function Definition");
        $2->set_return_type($1->get_name());
        $2->set_params(vector<string>());
        if (!st.insert($2)) {
            error_out << "At line no: " << lines << " Multiple declaration of function " << $2->get_name() << endl;
            error_count++;
        }
    }
    compound_statement
    {
        outlog << "At line no: " << lines << " func_definition : type_specifier ID LPAREN RPAREN compound_statement " << endl << endl;
        outlog << $1->get_name() << " " << $2->get_name() << "()\n" << $6->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + " " + $2->get_name() + "()\n" + $6->get_name(), "func_def");
    }
    ;

parameter_list : parameter_list COMMA type_specifier ID
    {
        outlog << "At line no: " << lines << " parameter_list : parameter_list COMMA type_specifier ID " << endl << endl;
        outlog << $1->get_name() << "," << $3->get_name() << " " << $4->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "," + $3->get_name() + " " + $4->get_name(), "parameter_list");
        $4->set_symbol_type("Variable");
        $4->set_return_type($3->get_name());
        // Check for duplicate parameters
        for (auto p : params) {
            if (p->get_name() == $4->get_name()) {
                error_out << "At line no: " << lines << " Multiple declaration of variable " << $4->get_name() << " in parameter of " << $4->get_name() << endl;
                error_count++;
                break;
            }
        }
        params.push_back($4);
        param_count++;
    }
    | parameter_list COMMA type_specifier
    {
        outlog << "At line no: " << lines << " parameter_list : parameter_list COMMA type_specifier " << endl << endl;
        outlog << $1->get_name() << "," << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "," + $3->get_name(), "parameter_list");
    }
    | type_specifier ID
    {
        outlog << "At line no: " << lines << " parameter_list : type_specifier ID " << endl << endl;
        outlog << $1->get_name() << " " << $2->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + " " + $2->get_name(), "parameter_list");
        $2->set_symbol_type("Variable");
        $2->set_return_type($1->get_name());
        params.push_back($2);
        param_count++;
    }
    | type_specifier
    {
        outlog << "At line no: " << lines << " parameter_list : type_specifier " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "parameter_list");
    }
    ;

compound_statement : LCURL
    {
        st.enter_scope();
    }
    statements RCURL
    {
        outlog << "At line no: " << lines << " compound_statement : LCURL statements RCURL " << endl << endl;
        outlog << "{\n" << $3->get_name() << "\n}" << endl << endl;
        $$ = new symbol_info("{\n" + $3->get_name() + "\n}", "compound_statement");
        if (param_count > 0) {
            for (auto param : params) {
                st.insert(param);
            }
            param_count = 0;
            params.clear();
        }
        st.print_all_scopes();
        st.exit_scope();
    }
    | LCURL RCURL
    {
        outlog << "At line no: " << lines << " compound_statement : LCURL RCURL " << endl << endl;
        outlog << "{\n}" << endl << endl;
        $$ = new symbol_info("{\n}", "compound_statement");
    }
    ;

var_declaration : type_specifier declaration_list SEMICOLON
    {
        outlog << "At line no: " << lines << " var_declaration : type_specifier declaration_list SEMICOLON " << endl << endl;
        outlog << $1->get_name() << " " << $2->get_name() << ";" << endl << endl;
        $$ = new symbol_info($1->get_name() + " " + $2->get_name() + ";", "var_declaration");
        string var_type = $1->get_name();
        if (var_type == "void") {
            error_out << "At line no: " << lines << " variable type can not be void " << endl;
            error_count++;
            var_type = "error";
        }
        stringstream ss_var($2->get_name());
        string token_var;
        while (getline(ss_var, token_var, ',')) {
            symbol_info *func = new symbol_info(token_var, "ID");
            size_t index_lthird = token_var.find("[");
            size_t index_rthird = token_var.find("]");
            if (index_lthird != string::npos) {
                func->set_name(token_var.substr(0, index_lthird));
                func->set_symbol_type("Array");
                func->set_return_type(var_type);
                string s = token_var.substr(index_lthird + 1, index_rthird - index_lthird - 1);
                func->set_size(stoi(s));
            } else {
                func->set_symbol_type("Variable");
                func->set_return_type(var_type);
            }
            if (!st.insert(func)) {
                error_out << "At line no: " << lines << " Multiple declaration of variable " << func->get_name() << endl;
                error_count++;
            }
        }
    }
    ;

type_specifier : INT
    {
        outlog << "At line no: " << lines << " type_specifier : INT " << endl << endl;
        outlog << "int" << endl << endl;
        $$ = new symbol_info("int", "type_specifier");
    }
    | FLOAT
    {
        outlog << "At line no: " << lines << " type_specifier : FLOAT " << endl << endl;
        outlog << "float" << endl << endl;
        $$ = new symbol_info("float", "type_specifier");
    }
    | VOID
    {
        outlog << "At line no: " << lines << " type_specifier : VOID " << endl << endl;
        outlog << "void" << endl << endl;
        $$ = new symbol_info("void", "type_specifier");
    }
    ;

declaration_list : declaration_list COMMA ID
    {
        outlog << "At line no: " << lines << " declaration_list : declaration_list COMMA ID " << endl << endl;
        outlog << $1->get_name() << "," << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "," + $3->get_name(), "declaration_list");
    }
    | declaration_list COMMA ID LTHIRD CONST_INT RTHIRD
    {
        outlog << "At line no: " << lines << " declaration_list : declaration_list COMMA ID LTHIRD CONST_INT RTHIRD " << endl << endl;
        outlog << $1->get_name() << "," << $3->get_name() << "[" << $5->get_name() << "]" << endl << endl;
        $$ = new symbol_info($1->get_name() + "," + $3->get_name() + "[" + $5->get_name() + "]", "declaration_list");
    }
    | ID
    {
        outlog << "At line no: " << lines << " declaration_list : ID " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "declaration_list");
    }
    | ID LTHIRD CONST_INT RTHIRD
    {
        outlog << "At line no: " << lines << " declaration_list : ID LTHIRD CONST_INT RTHIRD " << endl << endl;
        outlog << $1->get_name() << "[" << $3->get_name() << "]" << endl << endl;
        $$ = new symbol_info($1->get_name() + "[" + $3->get_name() + "]", "declaration_list");
    }
    ;

statements : statement
    {
        outlog << "At line no: " << lines << " statements : statement " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "statements");
    }
    | statements statement
    {
        outlog << "At line no: " << lines << " statements : statements statement " << endl << endl;
        outlog << $1->get_name() << "\n" << $2->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "\n" + $2->get_name(), "statements");
    }
    ;

statement : var_declaration
    {
        outlog << "At line no: " << lines << " statement : var_declaration " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "statement");
    }
    | expression_statement
    {
        outlog << "At line no: " << lines << " statement : expression_statement " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "statement");
    }
    | compound_statement
    {
        outlog << "At line no: " << lines << " statement : compound_statement " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "statement");
    }
    | FOR LPAREN expression_statement expression_statement expression RPAREN statement
    {
        outlog << "At line no: " << lines << " statement : FOR LPAREN expression_statement expression_statement expression RPAREN statement " << endl << endl;
        outlog << "for(" << $3->get_name() << $4->get_name() << $5->get_name() << ")\n" << $7->get_name() << endl << endl;
        $$ = new symbol_info("for(" + $3->get_name() + $4->get_name() + $5->get_name() + ")\n" + $7->get_name(), "statement");
    }
    | IF LPAREN expression RPAREN statement %prec IFX
    {
        outlog << "At line no: " << lines << " statement : IF LPAREN expression RPAREN statement " << endl << endl;
        outlog << "if(" << $3->get_name() << ")\n" << $5->get_name() << endl << endl;
        $$ = new symbol_info("if(" + $3->get_name() + ")\n" + $5->get_name(), "statement");
    }
    | IF LPAREN expression RPAREN statement ELSE statement
    {
        outlog << "At line no: " << lines << " statement : IF LPAREN expression RPAREN statement ELSE statement " << endl << endl;
        outlog << "if(" << $3->get_name() << ")\n" << $5->get_name() << "\nelse\n" << $7->get_name() << endl << endl;
        $$ = new symbol_info("if(" + $3->get_name() + ")\n" + $5->get_name() + "\nelse\n" + $7->get_name(), "statement");
    }
    | WHILE LPAREN expression RPAREN statement
    {
        outlog << "At line no: " << lines << " statement : WHILE LPAREN expression RPAREN statement " << endl << endl;
        outlog << "while(" << $3->get_name() << ")\n" << $5->get_name() << endl << endl;
        $$ = new symbol_info("while(" + $3->get_name() + ")\n" + $5->get_name(), "statement");
    }
    | PRINTLN LPAREN ID RPAREN SEMICOLON
    {
        outlog << "At line no: " << lines << " statement : PRINTLN LPAREN ID RPAREN SEMICOLON " << endl << endl;
        outlog << "printf(" << $3->get_name() << ");" << endl << endl;
        $$ = new symbol_info("printf(" + $3->get_name() + ");", "statement");
        symbol_info* sym = st.lookup($3);
        if (sym == nullptr) {
            error_out << "At line no: " << lines << " Undeclared variable " << $3->get_name() << endl;
            error_count++;
        }
    }
    | RETURN expression SEMICOLON
    {
        outlog << "At line no: " << lines << " statement : RETURN expression SEMICOLON " << endl << endl;
        outlog << "return " << $2->get_name() << ";" << endl << endl;
        $$ = new symbol_info("return " + $2->get_name() + ";", "statement");
    }
    ;

expression_statement : SEMICOLON
    {
        outlog << "At line no: " << lines << " expression_statement : SEMICOLON " << endl << endl;
        outlog << ";" << endl << endl;
        $$ = new symbol_info(";", "expression_statement");
    }
    | expression SEMICOLON
    {
        outlog << "At line no: " << lines << " expression_statement : expression SEMICOLON " << endl << endl;
        outlog << $1->get_name() << ";" << endl << endl;
        $$ = new symbol_info($1->get_name() + ";", "expression_statement");
    }
    ;

variable : ID
    {
        symbol_info* sym = st.lookup($1);
        if (sym == nullptr) {
            error_out << "At line no: " << lines << " Undeclared variable " << $1->get_name() << endl;
            error_count++;
            $$ = new symbol_info($1->get_name(), "variable");
            $$->set_return_type("error");
        } else if (sym->get_symbol_type() == "Array") {
            $$ = new symbol_info($1->get_name(), "variable");
            $$->set_return_type(sym->get_return_type());
            $$->set_symbol_type("Array");
        } else if (sym->get_symbol_type() != "Variable") {
            error_out << "At line no: " << lines << " " << $1->get_name() << " is not a variable" << endl;
            error_count++;
            $$ = new symbol_info($1->get_name(), "variable");
            $$->set_return_type("error");
        } else {
            $$ = new symbol_info($1->get_name(), "variable");
            $$->set_return_type(sym->get_return_type());
        }
        outlog << "At line no: " << lines << " variable : ID " << endl << endl;
        outlog << $1->get_name() << endl << endl;
    }
    | ID LTHIRD expression RTHIRD
    {
        symbol_info* sym = st.lookup($1);
        if (sym == nullptr) {
            error_out << "At line no: " << lines << " Undeclared variable " << $1->get_name() << endl;
            error_count++;
            $$ = new symbol_info($1->get_name() + "[" + $3->get_name() + "]", "variable");
            $$->set_return_type("error");
        } else if (sym->get_symbol_type() != "Array") {
            error_out << "At line no: " << lines << " variable is not of array type : " << $1->get_name() << endl;
            error_count++;
            $$ = new symbol_info($1->get_name() + "[" + $3->get_name() + "]", "variable");
            $$->set_return_type("error");
        } else if ($3->get_return_type() != "int") {
            error_out << "At line no: " << lines << " array index is not of integer type : " << $1->get_name() << endl;
            error_count++;
            $$ = new symbol_info($1->get_name() + "[" + $3->get_name() + "]", "variable");
            $$->set_return_type(sym->get_return_type());
        } else {
            $$ = new symbol_info($1->get_name() + "[" + $3->get_name() + "]", "variable");
            $$->set_return_type(sym->get_return_type());
        }
        outlog << "At line no: " << lines << " variable : ID LTHIRD expression RTHIRD " << endl << endl;
        outlog << $1->get_name() << "[" << $3->get_name() << "]" << endl << endl;
    }
    ;

expression : logic_expression
    {
        outlog << "At line no: " << lines << " expression : logic_expression " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "expression");
        $$->set_return_type($1->get_return_type());
    }
    | variable ASSIGNOP logic_expression
    {
        outlog << "At line no: " << lines << " expression : variable ASSIGNOP logic_expression " << endl << endl;
        outlog << $1->get_name() << "=" << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "=" + $3->get_name(), "expression");
        string var_type = $1->get_return_type();
        string expr_type = $3->get_return_type();
        if (var_type == "int" && expr_type == "float") {
            error_out << "At line no: " << lines << " Warning: Assignment of float value into variable of integer type " << endl;
        } else if (var_type != expr_type && expr_type != "void" && var_type != "error" && expr_type != "error") {
            error_out << "At line no: " << lines << " Type mismatch in assignment" << endl;
            error_count++;
        }
        if (expr_type == "void") {
            error_out << "At line no: " << lines << " operation on void type " << endl;
            error_count++;
        }
        $$->set_return_type(var_type);
    }
    ;

logic_expression : rel_expression
    {
        outlog << "At line no: " << lines << " logic_expression : rel_expression " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "logic_expression");
        $$->set_return_type($1->get_return_type());
    }
    | rel_expression LOGICOP rel_expression
    {
        outlog << "At line no: " << lines << " logic_expression : rel_expression LOGICOP rel_expression " << endl << endl;
        outlog << $1->get_name() << $2->get_name() << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + $2->get_name() + $3->get_name(), "logic_expression");
        if ($1->get_return_type() != "int" || $3->get_return_type() != "int") {
            error_out << "At line no: " << lines << " Logical operation requires integer operands" << endl;
            error_count++;
            $$->set_return_type("error");
        } else {
            $$->set_return_type("int");
        }
    }
    ;

rel_expression : simple_expression
    {
        outlog << "At line no: " << lines << " rel_expression : simple_expression " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "rel_expression");
        $$->set_return_type($1->get_return_type());
    }
    | simple_expression RELOP simple_expression
    {
        outlog << "At line no: " << lines << " rel_expression : simple_expression RELOP simple_expression " << endl << endl;
        outlog << $1->get_name() << $2->get_name() << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + $2->get_name() + $3->get_name(), "rel_expression");
        string t1 = $1->get_return_type();
        string t2 = $3->get_return_type();
        if ((t1 != "int" && t1 != "float") || (t2 != "int" && t2 != "float")) {
            error_out << "At line no: " << lines << " Relational operation requires arithmetic operands" << endl;
            error_count++;
            $$->set_return_type("error");
        } else {
            $$->set_return_type("int");
        }
    }
    ;

simple_expression : term
    {
        outlog << "At line no: " << lines << " simple_expression : term " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "simple_expression");
        $$->set_return_type($1->get_return_type());
    }
    | simple_expression ADDOP term
    {
        outlog << "At line no: " << lines << " simple_expression : simple_expression ADDOP term " << endl << endl;
        outlog << $1->get_name() << $2->get_name() << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + $2->get_name() + $3->get_name(), "simple_expression");
        string t1 = $1->get_return_type();
        string t2 = $3->get_return_type();
        if (t1 == "float" || t2 == "float") {
            $$->set_return_type("float");
        } else if (t1 == "int" && t2 == "int") {
            $$->set_return_type("int");
        } else {
            error_out << "At line no: " << lines << " Invalid operands for addition" << endl;
            error_count++;
            $$->set_return_type("error");
        }
    }
    ;

term : unary_expression
    {
        outlog << "At line no: " << lines << " term : unary_expression " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "term");
        $$->set_return_type($1->get_return_type());
    }
    | term MULOP unary_expression
    {
        outlog << "At line no: " << lines << " term : term MULOP unary_expression " << endl << endl;
        outlog << $1->get_name() << $2->get_name() << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + $2->get_name() + $3->get_name(), "term");
        string op = $2->get_name();
        string t1 = $1->get_return_type();
        string t2 = $3->get_return_type();
        if (op == "%") {
            if (t1 != "int" || t2 != "int") {
                error_out << "At line no: " << lines << " Modulus operator on non integer type " << endl;
                error_count++;
                $$->set_return_type("error");
            } else {
                $$->set_return_type("int");
            }
            if ($3->get_type() == "CONST_INT" && $3->get_name() == "0") {
                error_out << "At line no: " << lines << " Modulus by 0 " << endl;
                error_count++;
            }
        } else {
            if (t1 == "float" || t2 == "float") {
                $$->set_return_type("float");
            } else if (t1 == "int" && t2 == "int") {
                $$->set_return_type("int");
            } else {
                error_out << "At line no: " << lines << " Invalid operands for multiplication/division" << endl;
                error_count++;
                $$->set_return_type("error");
            }
            if (op == "/" && $3->get_type() == "CONST_INT" && $3->get_name() == "0") {
                error_out << "At line no: " << lines << " Division by zero" << endl;
                error_count++;
            }
        }
    }
    ;

unary_expression : ADDOP unary_expression
    {
        outlog << "At line no: " << lines << " unary_expression : ADDOP unary_expression " << endl << endl;
        outlog << $1->get_name() << $2->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + $2->get_name(), "unary_expression");
        $$->set_return_type($2->get_return_type());
    }
    | NOT unary_expression
    {
        outlog << "At line no: " << lines << " unary_expression : NOT unary_expression " << endl << endl;
        outlog << "!" << $2->get_name() << endl << endl;
        $$ = new symbol_info("!" + $2->get_name(), "unary_expression");
        if ($2->get_return_type() != "int") {
            error_out << "At line no: " << lines << " NOT operator requires integer operand" << endl;
            error_count++;
            $$->set_return_type("error");
        } else {
            $$->set_return_type("int");
        }
    }
    | factor
    {
        outlog << "At line no: " << lines << " unary_expression : factor " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "unary_expression");
        $$->set_return_type($1->get_return_type());
    }
    ;

factor : variable
    {
        outlog << "At line no: " << lines << " factor : variable " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "factor");
        if ($1->get_symbol_type() == "Array") {
            error_out << "At line no: " << lines << " variable is of array type : " << $1->get_name() << endl;
            error_count++;
            $$->set_return_type("error");
        } else {
            $$->set_return_type($1->get_return_type());
        }
    }
    | ID LPAREN argument_list RPAREN
    {
        symbol_info* func = st.lookup($1);
        if (func == nullptr) {
            error_out << "At line no: " << lines << " Undeclared function: " << $1->get_name() << endl;
            error_count++;
            $$ = new symbol_info($1->get_name() + "(" + $3->get_name() + ")", "factor");
            $$->set_return_type("error");
        } else if (func->get_symbol_type() != "Function Definition") {
            error_out << "At line no: " << lines << " " << $1->get_name() << " is not a function" << endl;
            error_count++;
            $$ = new symbol_info($1->get_name() + "(" + $3->get_name() + ")", "factor");
            $$->set_return_type("error");
        } else {
            vector<string> param_types = func->get_params();
            vector<string> arg_types = $3->get_params();
            if (param_types.size() != arg_types.size()) {
                error_out << "At line no: " << lines << " Inconsistencies in number of arguments in function call: " << $1->get_name() << endl;
                error_count++;
            } else {
                for (size_t i = 0; i < param_types.size(); i++) {
                    if (param_types[i] != arg_types[i]) {
                        error_out << "At line no: " << lines << " argument " << (i + 1) << " type mismatch in function call: " << $1->get_name() << endl;
                        error_count++;
                    }
                }
            }
            $$ = new symbol_info($1->get_name() + "(" + $3->get_name() + ")", "factor");
            $$->set_return_type(func->get_return_type());
        }
        outlog << "At line no: " << lines << " factor : ID LPAREN argument_list RPAREN " << endl << endl;
        outlog << $1->get_name() << "(" << $3->get_name() << ")" << endl << endl;
    }
    | LPAREN expression RPAREN
    {
        outlog << "At line no: " << lines << " factor : LPAREN expression RPAREN " << endl << endl;
        outlog << "(" << $2->get_name() << ")" << endl << endl;
        $$ = new symbol_info("(" + $2->get_name() + ")", "factor");
        $$->set_return_type($2->get_return_type());
    }
    | CONST_INT
    {
        outlog << "At line no: " << lines << " factor : CONST_INT " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "factor");
        $$->set_return_type($1->get_return_type());
    }
    | CONST_FLOAT
    {
        outlog << "At line no: " << lines << " factor : CONST_FLOAT " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "factor");
        $$->set_return_type($1->get_return_type());
    }
    | variable INCOP
    {
        outlog << "At line no: " << lines << " factor : variable INCOP " << endl << endl;
        outlog << $1->get_name() << "++" << endl << endl;
        $$ = new symbol_info($1->get_name() + "++", "factor");
        $$->set_return_type($1->get_return_type());
    }
    | variable DECOP
    {
        outlog << "At line no: " << lines << " factor : variable DECOP " << endl << endl;
        outlog << $1->get_name() << "--" << endl << endl;
        $$ = new symbol_info($1->get_name() + "--", "factor");
        $$->set_return_type($1->get_return_type());
    }
    ;

argument_list : arguments
    {
        outlog << "At line no: " << lines << " argument_list : arguments " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "argument_list");
        $$->set_params($1->get_params());
    }
    |
    {
        outlog << "At line no: " << lines << " argument_list :  " << endl << endl;
        outlog << "" << endl << endl;
        $$ = new symbol_info("", "argument_list");
        $$->set_params(vector<string>());
    }
    ;

arguments : arguments COMMA logic_expression
    {
        outlog << "At line no: " << lines << " arguments : arguments COMMA logic_expression " << endl << endl;
        outlog << $1->get_name() << "," << $3->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name() + "," + $3->get_name(), "arguments");
        $$->set_params($1->get_params());
        $$->add_param_type($3->get_return_type());
    }
    | logic_expression
    {
        outlog << "At line no: " << lines << " arguments : logic_expression " << endl << endl;
        outlog << $1->get_name() << endl << endl;
        $$ = new symbol_info($1->get_name(), "arguments");
        $$->add_param_type($1->get_return_type());
    }
    ;

%%

int main(int argc, char *argv[])
{
    if (argc != 2) {
        cout << "Please input file name" << endl;
        return 0;
    }
    yyin = fopen(argv[1], "r");
    outlog.open("20301216_log.txt", ios::trunc);
    error_out.open("20301216_error.txt", ios::trunc);
    st.enter_scope();
    if (yyin == NULL) {
        cout << "Couldn't open file" << endl;
        return 0;
    }
    yyparse();
    outlog << "Total lines: " << lines << endl;
    outlog << "Total errors: " << error_count << endl;
    error_out << "Total errors: " << error_count << endl;
    outlog.close();
    error_out.close();
    fclose(yyin);
    return 0;
}
