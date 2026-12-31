# ¿De qué película es?

Juego diario en inglés (por defecto) y español: cinco frases de películas famosas, y hay que adivinar de qué película es cada una. Es el hermano de [¿De qué libro es?](https://github.com/sergiorozalen/de-que-libro-es).

Es una web estática, sin compilación, servidor ni cookies. El progreso y la racha se guardan en el navegador de cada jugador.

- **Probarlo en local:** abre `index.html`.
- **Añadir frases:** edita `frases.js` (español) y `frases-en.js` (inglés). Son dos mazos independientes, pero cada obra lleva la misma clave en los dos. Los campos están explicados en sus comentarios. Cada cinco frases seguidas forman una ronda.
- **Aspecto:** `ink.css` e `ink.js`, los mismos dos archivos en todos los juegos de Irreflection Games.
- **Idioma:** los textos de la página están en `T`, en `index.html`. `?lang=es` o `?lang=en` abre un idioma concreto; la elección se guarda en el navegador.
- **Contenido:** solo frases cortas, con la película, la dirección y quién las dice. Las películas tienen derechos: no añadas diálogos largos, imágenes, carteles ni audio.
- **Publicarlo:** Settings > Pages > Deploy from a branch > `main` / root.

La lista «Más juegos» se edita en `juegos.js` de [de-que-libro-es](https://github.com/sergiorozalen/de-que-libro-es).
