SHELL := /bin/zsh
PATH  := /opt/homebrew/bin:/opt/homebrew/sbin:$(PATH)

CXX           := /opt/homebrew/opt/llvm/bin/clang++
LLVM_PROFDATA := /opt/homebrew/opt/llvm/bin/llvm-profdata
LLVM_COV      := /opt/homebrew/opt/llvm/bin/llvm-cov
CXXFLAGS      := -std=c++17 -Wall -Wextra -pedantic -O0 -g -fprofile-instr-generate -fcoverage-mapping

# --------------------
# Источники проекта
# --------------------
SRC := $(shell find sd -type f -name "*.cpp")

# --------------------
# Homebrew prefixes
# --------------------
GTEST_PREFIX  := $(shell brew --prefix googletest 2>/dev/null)
BOOST_PREFIX  := $(shell brew --prefix boost 2>/dev/null)
CATCH2_PREFIX := $(shell brew --prefix catch2 2>/dev/null)

# --------------------
# Google Test
# --------------------
GTEST_TESTS   := $(shell find tests/gtest -type f -name "*.cpp")
GTEST_INCLUDE := -I./sd -I$(GTEST_PREFIX)/include
GTEST_LIBS    := -L$(GTEST_PREFIX)/lib -lgtest -lgtest_main -lpthread

# --------------------
# Boost Test
# --------------------
BOOST_TESTS   := $(shell find tests/boost -type f -name "*.cpp")
BOOST_INCLUDE := -I./sd -I$(BOOST_PREFIX)/include
BOOST_LIB     := -L$(BOOST_PREFIX)/lib -lboost_unit_test_framework

# --------------------
# Catch2 Test
# --------------------
CATCH_MAIN    := tests/catch2/catch_main.cpp
CATCH_TESTS   := $(filter-out $(CATCH_MAIN), $(shell find tests/catch2 -type f -name "*.cpp"))
CATCH_SRCS    := $(shell find sd -type f -name "*.cpp")
CATCH_INCLUDE := -I./sd -I$(CATCH2_PREFIX)/include
CATCH_LIBS    := -L$(CATCH2_PREFIX)/lib -lCatch2Main -lCatch2

# --------------------
# Lint includes (важно для clang-tidy)
# --------------------
LINT_INCLUDES := -I. -I./sd \
  -I$(GTEST_PREFIX)/include \
  -I$(BOOST_PREFIX)/include \
  -I$(CATCH2_PREFIX)/include

.PHONY: all lint gtest gtest_coverage boost boost_coverage catch catch_coverage clean

# --------------------
# Основные цели
# --------------------
all:
	@echo "Цели: lint, gtest, gtest_coverage, boost, boost_coverage, catch, catch_coverage, clean"

# --------------------
# Линтинг
# --------------------
lint:
	@echo "🔍 Запуск clang-tidy..."
	@rm -f lint.log
	@for file in $(SRC) $(GTEST_TESTS) $(BOOST_TESTS) $(CATCH_TESTS) $(CATCH_MAIN); do \
		echo "→ Проверка $$file"; \
		clang-tidy "$$file" -- -std=c++17 $(LINT_INCLUDES) >> lint.log 2>&1 || true; \
	done
	@echo "✅ Линтинг завершён. Просмотреть: cat lint.log"

# --------------------
# Google Test
# --------------------
gtest:
	@echo "🧪 Компиляция Google Test тестов..."
	$(CXX) $(CXXFLAGS) $(GTEST_INCLUDE) $(SRC) $(GTEST_TESTS) -o runGTests $(GTEST_LIBS)
	@echo "🚀 Запуск Google Test тестов..."
	./runGTests
	@echo "\n⏱️  Запуск бенчмарков..."
	@./runGTests --gtest_filter='*BENCHMARK*' || true

gtest_coverage:
	@echo "🧪 Компиляция и запуск Google Test тестов с покрытием..."
	$(CXX) $(CXXFLAGS) $(GTEST_INCLUDE) $(SRC) $(GTEST_TESTS) -o runGTests $(GTEST_LIBS)
	LLVM_PROFILE_FILE=$(PWD)/coverage.profraw ./runGTests
	@echo "📝 Генерация отчёта покрытия..."
	$(LLVM_PROFDATA) merge -sparse $(PWD)/coverage.profraw -o coverage.profdata
	$(LLVM_COV) show ./runGTests \
		-instr-profile=coverage.profdata \
		-format=html \
		-output-dir=coverage_report \
		-Xdemangler=c++filt
	@echo "✅ Google Test coverage готов. Открыть: open coverage_report/index.html"

# --------------------
# Boost Test
# --------------------
boost:
	@echo "🧪 Компиляция Boost тестов..."
	$(CXX) $(CXXFLAGS) $(BOOST_INCLUDE) $(SRC) $(BOOST_TESTS) -o runBoostTests $(BOOST_LIB)
	@echo "🚀 Запуск Boost тестов..."
	./runBoostTests
	@echo "\n⏱️  Запуск бенчмарков..."
	@./runBoostTests --run_test='*/BENCHMARK*' --log_level=message || true

boost_coverage:
	@echo "🧪 Компиляция и запуск Boost тестов с покрытием..."
	$(CXX) $(CXXFLAGS) $(BOOST_INCLUDE) $(SRC) $(BOOST_TESTS) -o runBoostTests $(BOOST_LIB)
	LLVM_PROFILE_FILE=$(PWD)/coverage_boost.profraw ./runBoostTests
	@echo "📝 Генерация отчёта покрытия..."
	$(LLVM_PROFDATA) merge -sparse $(PWD)/coverage_boost.profraw -o coverage_boost.profdata
	$(LLVM_COV) show ./runBoostTests \
		-instr-profile=coverage_boost.profdata \
		-format=html \
		-output-dir=coverage_boost_report \
		-Xdemangler=c++filt
	@echo "✅ Boost coverage готов. Открыть: open coverage_boost_report/index.html"

# --------------------
# Catch2 Test
# --------------------
catch:
	@echo "🧪 Компиляция Catch2 тестов..."
	$(CXX) $(CXXFLAGS) $(CATCH_INCLUDE) $(CATCH_MAIN) $(CATCH_TESTS) $(CATCH_SRCS) \
		$(CATCH_LIBS) -o runCatchTests
	@echo "🚀 Запуск Catch2 тестов..."
	./runCatchTests
	@echo "\n⏱️  Запуск бенчмарков..."
	@./runCatchTests "[benchmark]" -s || true

catch_coverage:
	@echo "🧪 Компиляция и запуск Catch2 тестов с покрытием..."
	$(CXX) $(CXXFLAGS) $(CATCH_INCLUDE) $(CATCH_MAIN) $(CATCH_TESTS) $(CATCH_SRCS) \
		$(CATCH_LIBS) -o runCatchTests
	LLVM_PROFILE_FILE=$(PWD)/coverage_catch.profraw ./runCatchTests
	@echo "📝 Генерация отчёта покрытия..."
	$(LLVM_PROFDATA) merge -sparse $(PWD)/coverage_catch.profraw -o coverage_catch.profdata
	$(LLVM_COV) show ./runCatchTests \
		-instr-profile=coverage_catch.profdata \
		-format=html \
		-output-dir=coverage_catch_report \
		-Xdemangler=c++filt
	@echo "✅ Catch2 coverage готов. Открыть: open coverage_catch_report/index.html"

# --------------------
# Очистка
# --------------------
clean:
	rm -f runGTests runBoostTests runCatchTests \
	      coverage.profraw coverage.profdata \
	      coverage_boost.profraw coverage_boost.profdata \
	      coverage_catch.profraw coverage_catch.profdata
	rm -rf coverage_report coverage_boost_report coverage_catch_report
	rm -f lint.log
