$$
\begin{cases}
\text{Logo} = \left\{ (u, v) \in \mathbb{Z}^2 \;\middle|\; (x, y) \in \left( (E \setminus H) \setminus \bigcup_{k=0}^{11} B_k \right) \cup R \right\} \\[15pt]
x = \frac{u}{F_r} - x_{offset} \\[5pt]
y = v - y_{offset} \\[5pt]
F_r = 2.1 \\[5pt]
K_{Turbo} = \frac{27}{8(2+0+1+0)} \\[5pt]
T = m(3K_{Turbo} - 3) \\[15pt]
E = \left\{ (x,y) \in \mathbb{R}^2 \;\middle|\; \frac{x^2}{(3m K_{Turbo})^2} + \frac{y^2}{(3m)^2} \le 1 \right\} \\[10pt]
H = \left\{ (x,y) \in \mathbb{R}^2 \;\middle|\; x^2 + y^2 \le (1.75m)^2 \right\} \\[10pt]
R = \left\{ (x,y) \in \mathbb{R}^2 \;\middle|\; m^2 \le x^2 + y^2 \le (m+T)^2 \right\} \\[15pt]
B_k = \left\{ (x,y) \in \mathbb{R}^2 \;\middle|\; 
    \begin{aligned}
    & \left( m\sqrt{4.4^2+1.1^2} - \frac{T}{2} \right)^2 \le (x - X_k)^2 + (y - Y_k)^2 \le \left( m\sqrt{4.4^2+1.1^2} + \frac{T}{2} \right)^2 \\
    & \land \;\; -(x - X_k)\sin\left(\frac{\pi k}{6} + \varphi\right) + (y - Y_k)\cos\left(\frac{\pi k}{6} + \varphi\right) \ge 0
    \end{aligned}
\right\} \\[25pt]
X_k = m \left( 4.4\cos\frac{\pi k}{6} - 1.1\sin\frac{\pi k}{6} \right)\cos\varphi - m \left( 4.4\sin\frac{\pi k}{6} + 1.1\cos\frac{\pi k}{6} \right)\sin\varphi \\[10pt]
Y_k = m \left( 4.4\cos\frac{\pi k}{6} - 1.1\sin\frac{\pi k}{6} \right)\sin\varphi + m \left( 4.4\sin\frac{\pi k}{6} + 1.1\cos\frac{\pi k}{6} \right)\cos\varphi
\end{cases}
$$