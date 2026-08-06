CC=clang
CFLAGS=-Wall -Wextra -Werror -pedantic -O3
DEBUG=$(CFLAGS) -g
CLIBS=-lm -lcurl -lpthread
SRCS=fast.c
BUILD_DIR=.build
TARGET=$(BUILD_DIR)/fast

OS=$(shell uname -s)

.PHONY: all test install uninstall clean

all: $(TARGET)

$(TARGET): $(SRCS)
	mkdir -p $(BUILD_DIR)
	$(CC) $(CFLAGS) $(SRCS) $(CLIBS) -o $(TARGET)

test: $(TARGET)
	$(CC) $(DEBUG) $(SRCS) $(CLIBS) -o $(TARGET)
	valgrind --leak-check=full --track-origins=yes --show-leak-kinds=all ./$(TARGET)

install: all
ifeq ($(OS),Linux)
	install -Dm755 $(TARGET) /usr/local/bin/fast
else ifeq ($(OS),Darwin)
	install -m755 $(TARGET) /usr/local/bin/fast
else
	@echo "Unsupported OS: $(OS)"
endif

uninstall:
	rm -f /usr/local/bin/fast

clean:
	$(RM) -r $(BUILD_DIR)
