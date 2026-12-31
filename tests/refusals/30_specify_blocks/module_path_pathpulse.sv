module Child(input a, output b);
  assign b = a;
  specify
    specparam PATHPULSE$ = (1, 2);
    (a => b) = 3;
  endspecify
endmodule

module Top;
  reg a;
  wire b;
  Child child (a, b);
endmodule
