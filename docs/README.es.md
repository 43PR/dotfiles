<div align="center">

<img width="2171" height="724" alt="43pr_dotfiles_combined" src="../assets/banner.png" />

<p align="center">
<img src="https://img.shields.io/badge/HYPRLAND-0.57-667A82?style=flat&labelColor=101418" height="20" alt="Hyprland">
<a href="https://discord.gg/j32UAE4WFP"><img src="https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fdiscord.com%2Fapi%2Finvites%2Fj32UAE4WFP%3Fwith_counts%3Dtrue&query=%24.approximate_member_count&style=flat&logo=discord&logoColor=ffffff&label=DISCORD&labelColor=101418&color=7289a8" height="20" alt="Discord"></a>
<a href="https://www.youtube.com/@43PR"><img src="https://img.shields.io/badge/YOUTUBE-SUSCRIBIRSE-b05a63?style=flat&logo=youtube&logoColor=ffffff&labelColor=101418" height="20" alt="YouTube"></a>
<a href="https://ko-fi.com/43pr"><img src="https://img.shields.io/badge/DONAR-KOFI?style=flat&logo=ko-fi&logoColor=ffffff&label=KO--FI&labelColor=101418&color=9a6570" height="20" alt="Ko-Fi"></a>
</p>

<b><a href="#características">Características</a>  ·  <a href="#instalación">Instalación</a></b>

</div>

<img width="1920" height="1080" alt="1793227457" src="../assets/desktop.png" />

<p align="center">
  <sub>
    <a href="../README.md">English</a> · <b>Español</b> · <a href="README.ru.md">Русский</a>
  </sub>
</p>

<details>
<summary><b>✧ Preguntas frecuentes</b></summary>

<br>

**¿Qué es esto?**
Un escritorio de Linux completo y personalizable: barra, ajustes del sistema y menús para personalizar tu escritorio. Construido sobre **Hyprland** (gestor de ventanas) y **Quickshell** (con lo que están hechos la barra y los menús).

**¿Dónde puedo obtener ayuda?**
Únete al Discord (botón de arriba). Los problemas se resuelven más rápido ahí.

**¿Objetivos?**
Mantener todo simple, rápido, práctico y fácil de personalizar sin editar archivos de configuración.

**¿Qué distribuciones son compatibles?**
Arch, CachyOS, EndeavourOS, Manjaro, etc.

**¿Necesito una instalación nueva?**
Se recomienda una instalación mayormente limpia. Las configuraciones reemplazadas se respaldan automáticamente.

**¿Qué hardware necesito?**
- RAM: 4 GB mínimo, 8 GB recomendado.
- GPU: Intel, AMD o NVIDIA con controladores compatibles con Wayland.
- Pantalla: se recomienda FHD o superior.

**¿Funcionará en mi laptop vieja?**
Sí. Hice este proyecto en una laptop Dell con un i5 de 6.ª generación y gráficos integrados, así que debería funcionar muy fluido en otras papas también :).

**Soy nuevo en Linux, ¿por dónde empiezo?**
Recomiendo ver este [tutorial de CachyOS](https://youtu.be/eo9MejbzWto). Sáltate la parte de configuración del video y solo ejecuta el comando de instalación después de instalar el sistema.

</details>

## Características

- **Quickshell** — Componentes de escritorio rápidos, ligeros y personalizables.
- **Barra superior** — Barra personalizable con ajustes y accesos rápidos.
- **Ajustes** — Ajustes del sistema, apariencia de Hyprland y temas.
- **Selector de fondos** — Personalizable | Colores generados a partir del fondo y fondos animados.
- **Temas predefinidos** — Monochrome, Nord, Tokyo Night y más, con soporte para temas propios.
- **Lanzador de aplicaciones** — Personalizable | Búsqueda de apps, historial del portapapeles y control de opacidad.
- **Zsh + Starship** — Shell mejorado con autosugerencias e historial de comandos.

> Pasa el cursor sobre los elementos para ver sus acciones.

---
## Instalación

**LEE TODO**

Funciona en Arch, CachyOS, EndeavourOS, Manjaro, etc.

Está pensado principalmente para una instalación limpia (los archivos de configuración existentes que se reemplacen se respaldarán automáticamente).

**Primero instala git, luego usa el siguiente comando y continúa con la instalación hasta que termine**

```bash
sudo pacman -S git
```

```bash
git clone https://github.com/43PR/dotfiles.git
cd dotfiles
chmod +x install.sh
./install.sh
```

Cuando la instalación termine, cierra sesión y vuelve a iniciarla.

> Revisa primero los ajustes y los atajos de teclado.
>
> Haz clic derecho en los componentes del escritorio para personalizarlos.
>
> Para cerrar los componentes usa la tecla Esc o el mismo atajo.

> [!important]
> **No muevas ni borres el repositorio dotfiles después de la instalación.**
>
> Esta configuración usa **enlaces simbólicos (symlinks)** que apuntan a archivos dentro del repositorio clonado. Si mueves o borras el repositorio, esos enlaces se romperán.
>
> Si cambias el repositorio de lugar, simplemente ejecuta:
>
> ```bash
> ./install.sh
> ```
>
> El instalador actualizará los enlaces existentes para que apunten a la nueva ubicación.

---

### Créditos

**Selector de fondos:** modificado, originalmente basado en [hyprquickpaper](https://github.com/iamsurjog/hyprquickpaper) de iamsurjog.

**Arte del banner:** por cherry✟ ([@aletiune](https://x.com/aletiune)).
