Shader "Custom/Sphere-INSTANCE-14"
{
    Properties
    {
        _Color ("Sphere Color", Color) = (1, 0.5, 0, 1)
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Name "ForwardBase"
            Tags { "LightMode"="ForwardBase" }

            HLSLPROGRAM
            #pragma target 5.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
     
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float2 uv2 : TEXCOORD1; // Reads the baked sphere anchor centers cleanly
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float4 color : COLOR;
            };

            float4 _Color;

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                
                float3 vertexPos = v.vertex.xyz;
                float2 sphereAnchor = v.uv2; // [cite: 38]

                // BYPASS DEFORMATION: Vertices remain exactly at their local baked positions layout
                // No anchor displacement offset is calculated or added here.

                // Pure color layout configurations
                if (abs(sphereAnchor.x) < 1.5f && abs(sphereAnchor.y) < 1.5f) 
                {
                    o.color = float4(0.0f, 1.0f, 0.5f, 1.0f); // Neon Emerald for active internal nodes [cite: 44]
                }
                else
                {
                    o.color = _Color; // Perimeter nodes [cite: 45]
                }
                
                o.vertex = UnityObjectToClipPos(float4(vertexPos, 1.0f)); // [cite: 45]
                return o;
            }

            float4 frag (v2f i) : SV_Target
            {
                return i.color; // [cite: 46]
            }
            ENDHLSL
        }
    }
}