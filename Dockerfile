# Fresh-install test: docker build -t dotfiles-test . && docker run --rm --network host dotfiles-test --only repos,dotfiles,user,tools
FROM fedora:45
RUN dnf -y install sudo git fontconfig util-linux-user zsh flatpak && dnf clean all \
	&& useradd -m tester && echo 'tester ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/tester
USER tester
WORKDIR /home/tester/dotfiles
COPY --chown=tester . .
ENTRYPOINT ["./install.sh"]
