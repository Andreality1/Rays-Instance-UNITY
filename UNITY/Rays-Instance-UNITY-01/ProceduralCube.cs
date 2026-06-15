using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetaball : MonoBehaviour
{
    [Header("Shader References")]
    public Shader metaballShader;

    [Header("Visual Configurations")]
    public Color metaballColor = new Color(0.0f, 0.8f, 1.0f, 1.0f);
    [Range(0.01f, 0.5f)] public float blendSmoothness = 0.15f;
    [Range(0.05f, 0.4f)] public float baseBallRadius = 0.15f;

    private Material targetMaterial;
    private Mesh proceduralCubeMesh;

    void Start()
    {
        if (metaballShader == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetaball");
            if (metaballShader == null)
            {
                Debug.LogError("Shader 'Custom/ProceduralCubeMetaball' missing! Please assign it.");
                return;
            }
        }

        BuildProceduralCube();

        GetComponent<MeshFilter>().sharedMesh = proceduralCubeMesh;
        targetMaterial = new Material(metaballShader);
        GetComponent<MeshRenderer>().material = targetMaterial;

        UpdateProperties();
    }

    void Update()
    {
        if (targetMaterial != null)
        {
            UpdateProperties();
        }
    }

    void UpdateProperties()
    {
        targetMaterial.SetColor("_Color", metaballColor);
        targetMaterial.SetFloat("_Smoothness", blendSmoothness);
        targetMaterial.SetFloat("_BallRadius", baseBallRadius);
    }

    void BuildProceduralCube()
    {
        proceduralCubeMesh = new Mesh();
        proceduralCubeMesh.name = "Procedural_Bounding_Cube";

        // Bounding cube spanning exactly from -0.5 to 0.5 on all axes locally
        float size = 0.5f;

        Vector3[] vertices = new Vector3[24];
        int[] triangles = new int[36];

        // Front Face
        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);

        // Back Face
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);

        // Left Face
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);

        // Right Face
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);

        // Top Face
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);

        // Bottom Face
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            triangles[triIdx + 0] = i + 0;
            triangles[triIdx + 1] = i + 2;
            triangles[triIdx + 2] = i + 1;

            triangles[triIdx + 3] = i + 0;
            triangles[triIdx + 4] = i + 3;
            triangles[triIdx + 5] = i + 2;

            triIdx += 6;
        }

        proceduralCubeMesh.vertices = vertices;
        proceduralCubeMesh.triangles = triangles;
        proceduralCubeMesh.RecalculateBounds();
    }
}