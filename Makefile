API_DIR   := ../cloud-bills
RESOURCES := CloudBills/CloudBills/Resources
BINARY    := $(RESOURCES)/cloud-bills-server

.PHONY: build-server clean-server

build-server:
	mkdir -p $(RESOURCES)
	cd $(API_DIR) && bun build --compile src/index.ts --outfile $(CURDIR)/$(BINARY)
	chmod +x $(BINARY)

clean-server:
	rm -f $(BINARY)
